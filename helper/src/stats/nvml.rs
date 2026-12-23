//! The few calls of NVIDIA's management library that the shell needs. It comes with the driver.
#![expect(unsafe_code, reason = "a C library that is loaded only where the driver is")]
use crate::sys;
use libloading::{Library, Symbol};
use std::collections::HashMap;
use std::ffi::{CStr, CString, c_char, c_int, c_uint, c_ulonglong, c_void};

type Card = *mut c_void;

#[repr(C)]
#[derive(Clone, Copy, Default)]
struct Use {
    pid: c_uint,
    time: c_ulonglong,
    sm: c_uint,
    mem: c_uint,
    enc: c_uint,
    dec: c_uint,
}

pub struct Nvml {
    lib: Option<Library>,
    cards: HashMap<String, Card>,
    seen: HashMap<String, u64>,
}

#[derive(Default)]
pub struct Reading {
    pub load: u32,
    pub video: u32,
    pub temp: u32,
    pub used: u64,
    pub total: u64,
    pub freq: u32,
    pub max_freq: u32,
}

impl Nvml {
    pub fn new() -> Self {
        let bound = sys::names("/sys/bus/pci/drivers/nvidia").iter().any(|n| n.contains(':'));
        let names = ["libnvidia-ml.so.1", "/run/opengl-driver/lib/libnvidia-ml.so.1"];
        // SAFETY: the driver's own library; its start-up code has no demands on the caller.
        let open = |name| unsafe { Library::new(name) }.ok();
        let lib = names.into_iter().filter(|_| bound).filter_map(open).find(|lib| {
            // SAFETY: nvmlInit_v2 takes nothing and returns a status.
            unsafe { lib.get::<unsafe extern "C" fn() -> c_int>(b"nvmlInit_v2") }
                .is_ok_and(|init| unsafe { init() } == 0)
        });
        Self { lib, cards: HashMap::new(), seen: HashMap::new() }
    }

    pub fn has(&self, slot: &str) -> bool {
        self.cards.contains_key(slot)
    }

    /// Finds the card at a PCI address; false when it is not one of NVIDIA's.
    pub fn find(&mut self, slot: &str) -> bool {
        if self.has(slot) {
            return true;
        }
        let (Some(lib), Ok(id)) = (&self.lib, CString::new(slot)) else { return false };
        let mut card: Card = std::ptr::null_mut();
        // SAFETY: the signature of nvml.h; both pointers live through the call.
        let found = unsafe {
            lib.get::<unsafe extern "C" fn(*const c_char, *mut Card) -> c_int>(
                b"nvmlDeviceGetHandleByPciBusId_v2",
            )
            .is_ok_and(|get| get(id.as_ptr(), &raw mut card) == 0)
        };
        if found {
            self.cards.insert(slot.to_owned(), card);
        }
        found
    }

    /// Calls `nvmlDeviceGet<name>(card, out)`, or with `which` between the two.
    fn get<T: Copy + Default>(&self, slot: &str, name: &str, which: Option<c_uint>) -> T {
        let mut out = T::default();
        let (Some(lib), Some(&card)) = (&self.lib, self.cards.get(slot)) else { return out };
        let symbol = format!("nvmlDeviceGet{name}");
        // SAFETY: the callers below pass the type that nvml.h has for each name.
        let status = unsafe {
            match which {
                None => lib
                    .get(symbol.as_bytes())
                    .map(|f: Symbol<'_, unsafe extern "C" fn(Card, *mut T) -> c_int>| f(card, &raw mut out)),
                Some(which) => lib.get(symbol.as_bytes()).map(
                    |f: Symbol<'_, unsafe extern "C" fn(Card, c_uint, *mut T) -> c_int>| {
                        f(card, which, &raw mut out)
                    },
                ),
            }
        };
        if matches!(status, Ok(0)) { out } else { T::default() }
    }

    pub fn name(&self, slot: &str) -> String {
        let mut text = [0 as c_char; 96];
        let (Some(lib), Some(&card)) = (&self.lib, self.cards.get(slot)) else { return String::new() };
        // SAFETY: the library writes at most 96 bytes and ends them with a zero.
        unsafe {
            let Ok(get) =
                lib.get::<unsafe extern "C" fn(Card, *mut c_char, c_uint) -> c_int>(b"nvmlDeviceGetName")
            else {
                return String::new();
            };
            if get(card, text.as_mut_ptr(), 96) != 0 {
                return String::new();
            }
            CStr::from_ptr(text.as_ptr()).to_string_lossy().into_owned()
        }
    }

    fn video(&self, slot: &str) -> u32 {
        let (mut load, mut period): (c_uint, c_uint) = (0, 0);
        let (Some(lib), Some(&card)) = (&self.lib, self.cards.get(slot)) else { return 0 };
        // SAFETY: the signature of nvml.h; both pointers live through the call.
        let done = unsafe {
            lib.get::<unsafe extern "C" fn(Card, *mut c_uint, *mut c_uint) -> c_int>(
                b"nvmlDeviceGetDecoderUtilization",
            )
            .is_ok_and(|get| get(card, &raw mut load, &raw mut period) == 0)
        };
        if done { load } else { 0 }
    }

    pub fn sample(&self, slot: &str) -> Reading {
        let [total, _, used] = self.get::<[c_ulonglong; 3]>(slot, "MemoryInfo", None);
        let [load, _] = self.get::<[c_uint; 2]>(slot, "UtilizationRates", None);
        Reading {
            load,
            video: self.video(slot),
            temp: self.get(slot, "Temperature", Some(0)),
            used,
            total,
            freq: self.get(slot, "ClockInfo", Some(0)),
            max_freq: self.get(slot, "MaxClockInfo", Some(0)),
        }
    }

    /// Per cent by process since the last call.
    pub fn processes(&mut self, slot: &str) -> HashMap<u32, f64> {
        let (Some(lib), Some(&card)) = (&self.lib, self.cards.get(slot)) else { return HashMap::new() };
        let since = self.seen.get(slot).copied().unwrap_or(0);
        let mut rows = [Use::default(); 256];
        let mut count: c_uint = 256;
        // SAFETY: the library writes at most `count` rows of the struct of nvml.h.
        let done = unsafe {
            lib.get::<unsafe extern "C" fn(Card, *mut Use, *mut c_uint, c_ulonglong) -> c_int>(
                b"nvmlDeviceGetProcessUtilization",
            )
            .is_ok_and(|get| get(card, rows.as_mut_ptr(), &raw mut count, since) == 0)
        };
        if !done {
            return HashMap::new();
        }
        let rows = &rows[..(count as usize).min(256)];
        self.seen.insert(slot.to_owned(), rows.iter().map(|r| r.time).max().unwrap_or(since));
        rows.iter().filter(|r| r.sm <= 100).map(|r| (r.pid, f64::from(r.sm))).collect()
    }
}
