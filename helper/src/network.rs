//! Network status and connections through `NetworkManager`. Passwords travel over stdin and D-Bus only.
use crate::sys::Res;
use serde_json::{Value, json};
use std::collections::HashMap;
use std::process::ExitCode;
use std::time::{Duration, Instant};
use zbus::blocking::{Connection, Proxy};
use zbus::zvariant::{self, ObjectPath, OwnedObjectPath, OwnedValue};

const BUS: &str = "org.freedesktop.NetworkManager";
const BASE: &str = "/org/freedesktop/NetworkManager";
const SETTINGS: &str = "/org/freedesktop/NetworkManager/Settings";

type Map = HashMap<String, OwnedValue>;
type Profile = HashMap<String, Map>;

struct Manager {
    bus: Connection,
}

fn get<T: TryFrom<OwnedValue>>(map: &Map, key: &str) -> Res<T> {
    let value = map.get(key).ok_or_else(|| format!("NetworkManager did not say {key}"))?;
    T::try_from(value.try_clone()?).map_err(|_| format!("NetworkManager gave a strange {key}").into())
}

fn owned<'a>(value: impl Into<zvariant::Value<'a>>) -> Res<OwnedValue> {
    Ok(OwnedValue::try_from(value.into())?)
}

/// What a D-Bus error says, without its name.
fn said(error: zbus::Error) -> String {
    match error {
        zbus::Error::MethodError(_, Some(text), _) => text,
        other => other.to_string(),
    }
}

impl Manager {
    fn proxy<'a>(&self, path: &'a str, interface: &str) -> Res<Proxy<'a>> {
        Ok(Proxy::new(&self.bus, BUS, path, format!("{BUS}{interface}"))?)
    }

    fn props(&self, path: &str, interface: &str) -> Res<Map> {
        let proxy = Proxy::new(&self.bus, BUS, path, "org.freedesktop.DBus.Properties")?;
        proxy.call("GetAll", &(format!("{BUS}{interface}"),)).map_err(|e| said(e).into())
    }

    fn wifi_devices(&self) -> Res<Vec<OwnedObjectPath>> {
        let all: Vec<OwnedObjectPath> = self.proxy(BASE, "")?.call("GetDevices", &()).map_err(said)?;
        let wifi = |path: &OwnedObjectPath| {
            self.props(path, ".Device").and_then(|p| get::<u32>(&p, "DeviceType")).is_ok_and(|kind| kind == 2)
        };
        Ok(all.into_iter().filter(wifi).collect())
    }

    fn profiles(&self) -> Res<Vec<(OwnedObjectPath, Profile)>> {
        let paths: Vec<OwnedObjectPath> =
            self.proxy(SETTINGS, ".Settings")?.call("ListConnections", &()).map_err(said)?;
        let mut out = Vec::new();
        for path in paths {
            let settings =
                self.proxy(&path, ".Settings.Connection")?.call("GetSettings", &()).map_err(said)?;
            out.push((path, settings));
        }
        Ok(out)
    }

    fn status(&self) -> Res<Value> {
        let state = self.props(BASE, "")?;
        let mut connections = Vec::new();
        let mut active: HashMap<String, String> = HashMap::new();
        for path in get::<Vec<OwnedObjectPath>>(&state, "ActiveConnections")? {
            // It can end between the two questions.
            let Ok(p) = self.props(&path, ".Connection.Active") else { continue };
            active.insert(get(&p, "Uuid")?, path.to_string());
            if get::<u32>(&p, "State")? == 2 {
                let (name, kind) = (get::<String>(&p, "Id")?, get::<String>(&p, "Type")?);
                connections.push(json!({ "name": name, "type": kind, "path": path.as_str() }));
            }
        }
        // Saved VPN and WireGuard profiles, so they can be turned on and off.
        let mut vpns: Vec<(String, Value)> = Vec::new();
        for (path, settings) in self.profiles()? {
            let Some(connection) = settings.get("connection") else { continue };
            if ["vpn", "wireguard"].contains(&get::<String>(connection, "type")?.as_str()) {
                let name: String = get(connection, "id")?;
                let on = active.get(&get::<String>(connection, "uuid")?).cloned().unwrap_or_default();
                vpns.push((
                    name.to_lowercase(),
                    json!({ "name": name, "path": path.as_str(), "active": on }),
                ));
            }
        }
        vpns.sort_by(|a, b| a.0.cmp(&b.0));
        let devices = self.wifi_devices()?;
        let mut networks: Vec<(bool, u8, String, &str, Value)> = Vec::new();
        for device in &devices {
            let current: OwnedObjectPath =
                get(&self.props(device, ".Device.Wireless")?, "ActiveAccessPoint")?;
            let points: Vec<OwnedObjectPath> =
                self.proxy(device, ".Device.Wireless")?.call("GetAllAccessPoints", &()).map_err(said)?;
            for path in points {
                let Ok(p) = self.props(&path, ".AccessPoint") else { continue };
                let ssid = String::from_utf8_lossy(&get::<Vec<u8>>(&p, "Ssid")?).into_owned();
                if ssid.is_empty() {
                    continue;
                }
                let flags = get::<u32>(&p, "RsnFlags")? | get::<u32>(&p, "WpaFlags")?;
                let security = match flags {
                    f if f & 0x200 != 0 => "enterprise",
                    f if f & 0x400 != 0 => "sae",
                    f if f & 0x100 != 0 => "wpa-psk",
                    _ if get::<u32>(&p, "Flags")? & 1 != 0 => "unsupported",
                    _ => "open",
                };
                let (on, strength) = (path == current, get::<u8>(&p, "Strength")?);
                let one = json!({ "ssid": ssid, "strength": strength, "security": security, "active": on,
                                  "path": path.as_str(), "device": device.as_str() });
                networks.push((on, strength, ssid, security, one));
            }
        }
        networks.sort_by_key(|n| (!n.0, std::cmp::Reverse(n.1)));
        // One network has many access points: keep the best.
        let mut best: Vec<(String, &str, Value)> = Vec::new();
        for (_, _, ssid, security, one) in networks {
            if !best.iter().any(|b| b.0 == ssid && b.1 == security) {
                best.push((ssid, security, one));
            }
        }
        Ok(json!({
            "available": true, "wifi": get::<bool>(&state, "WirelessEnabled")?, "hasWifi": !devices.is_empty(),
            "connections": connections,
            "networks": best.into_iter().map(|b| b.2).collect::<Vec<_>>(),
            "vpns": vpns.into_iter().map(|v| v.1).collect::<Vec<_>>(),
        }))
    }

    fn act(&self, request: &Value) -> Res {
        let text = |key: &str| request[key].as_str().unwrap_or_default();
        let path = |text: &str| ObjectPath::try_from(text.to_owned()).map_err(|_| "Unknown connection");
        let root = path("/")?;
        let manager = self.proxy(BASE, "")?;
        match text("action") {
            "radio" => {
                let on = request["enabled"].as_bool().unwrap_or(false);
                manager.set_property("WirelessEnabled", on).map_err(|e| said(e.into()))?;
            }
            "scan" => {
                for device in self.wifi_devices()? {
                    let options: HashMap<&str, zvariant::Value<'_>> = HashMap::new();
                    let proxy = self.proxy(&device, ".Device.Wireless")?;
                    proxy.call::<_, _, ()>("RequestScan", &(options,)).map_err(said)?;
                }
            }
            "disconnect" => {
                manager.call::<_, _, ()>("DeactivateConnection", &(path(text("path"))?,)).map_err(said)?;
            }
            "vpn" if request["enabled"] == true => {
                let (profile, any) = (path(text("path"))?, &root);
                manager
                    .call::<_, _, OwnedObjectPath>("ActivateConnection", &(profile, any, any))
                    .map_err(said)?;
            }
            "vpn" => {
                if !text("active").is_empty() {
                    manager
                        .call::<_, _, ()>("DeactivateConnection", &(path(text("active"))?,))
                        .map_err(said)?;
                }
            }
            "connect" => self.connect(&manager, &request["network"], text("password"))?,
            _ => return Err("Unknown network action".into()),
        }
        Ok(())
    }

    fn connect(&self, manager: &Proxy<'_>, network: &Value, password: &str) -> Res {
        let text = |key: &str| network[key].as_str().unwrap_or_default();
        let path = |key: &str| ObjectPath::try_from(text(key).to_owned()).map_err(|_| "Unknown network");
        let (point, device, security) = (path("path")?, path("device")?, text("security"));
        let has_password = ["wpa-psk", "sae"].contains(&security);
        let ssid: Vec<u8> = get(&self.props(&point, ".AccessPoint")?, "Ssid")?;
        for (saved, mut settings) in self.profiles()? {
            let same = settings.get("802-11-wireless").and_then(|w| get::<Vec<u8>>(w, "ssid").ok());
            if same.as_ref() != Some(&ssid) {
                continue;
            }
            let secret = settings.get("802-11-wireless-security").filter(|s| !s.is_empty());
            let management = secret.and_then(|s| get::<String>(s, "key-mgmt").ok()).unwrap_or_default();
            if has_password && !["wpa-psk", "sae"].contains(&management.as_str())
                || security == "open" && secret.is_some()
            {
                continue;
            }
            if has_password && !password.is_empty() {
                let secret = settings.entry("802-11-wireless-security".into()).or_default();
                secret.insert("psk".into(), owned(password)?);
                secret.insert("psk-flags".into(), owned(0_u32)?);
                let proxy = self.proxy(&saved, ".Settings.Connection")?;
                proxy.call::<_, _, ()>("Update", &(settings,)).map_err(said)?;
            }
            let active: OwnedObjectPath =
                manager.call("ActivateConnection", &(&saved, &device, &point)).map_err(said)?;
            return self.wait(&active);
        }
        if ["enterprise", "unsupported"].contains(&security) {
            return Err("Configure this network in Advanced connections first.".into());
        }
        if security != "open" && password.is_empty() {
            return Err("Enter the Wi-Fi password for this new connection.".into());
        }
        let auto = || -> Res<Map> { Ok(Map::from([("method".into(), owned("auto")?)])) };
        let mut settings = Profile::from([
            (
                "connection".into(),
                Map::from([("id".into(), owned(text("ssid"))?), ("type".into(), owned("802-11-wireless")?)]),
            ),
            (
                "802-11-wireless".into(),
                Map::from([("ssid".into(), owned(ssid)?), ("mode".into(), owned("infrastructure")?)]),
            ),
            ("ipv4".into(), auto()?),
            ("ipv6".into(), auto()?),
        ]);
        if security != "open" {
            let secret = Map::from([("key-mgmt".into(), owned(security)?), ("psk".into(), owned(password)?)]);
            settings.insert("802-11-wireless-security".into(), secret);
        }
        let (_, active): (OwnedObjectPath, OwnedObjectPath) =
            manager.call("AddAndActivateConnection", &(settings, &device, &point)).map_err(said)?;
        self.wait(&active)
    }

    fn wait(&self, active: &OwnedObjectPath) -> Res {
        let start = Instant::now();
        while start.elapsed() < Duration::from_secs(45) {
            let state = self
                .props(active, ".Connection.Active")
                .and_then(|p| get::<u32>(&p, "State"))
                .map_err(|_| "Connection ended. Check the password or edit the saved profile in Advanced.")?;
            match state {
                2 => return Ok(()),
                4 => return Err("Connection failed. Check the password and network settings.".into()),
                _ => std::thread::sleep(Duration::from_millis(500)),
            }
        }
        Err("Connection timed out. Check the network status or Advanced settings.".into())
    }
}

fn answer(args: &[&str]) -> Res<Value> {
    let manager = Manager { bus: Connection::system()? };
    if args == ["status"] {
        return manager.status();
    }
    let mut line = String::new();
    std::io::stdin().read_line(&mut line)?;
    manager.act(&serde_json::from_str(&line)?)?;
    Ok(json!({ "error": "" }))
}

/// `network status`, or `network action` with a request on stdin.
pub fn run(args: &[&str]) -> ExitCode {
    match answer(args) {
        Ok(value) => {
            println!("{value}");
            ExitCode::SUCCESS
        }
        Err(error) => {
            println!(
                "{}",
                json!({ "available": false, "connections": [], "networks": [], "error": error.to_string() })
            );
            ExitCode::FAILURE
        }
    }
}
