//! Two questions to the compositor: which screens and modes there are, and which windows.
use crate::sys::Res;
use serde::{Deserialize, Serialize};
use std::sync::mpsc;
use std::time::Duration;
use wayland_client::backend::ObjectId;
use wayland_client::globals::{GlobalListContents, registry_queue_init};
use wayland_client::protocol::wl_registry::{self, WlRegistry};
use wayland_client::{Connection, Dispatch, EventQueue, Proxy, QueueHandle, event_created_child};
use wayland_protocols::ext::foreign_toplevel_list::v1::client::{
    ext_foreign_toplevel_handle_v1::{self, ExtForeignToplevelHandleV1},
    ext_foreign_toplevel_list_v1::{self, ExtForeignToplevelListV1},
};
use wayland_protocols_wlr::output_management::v1::client::{
    zwlr_output_head_v1::{self, ZwlrOutputHeadV1},
    zwlr_output_manager_v1::{self, ZwlrOutputManagerV1},
    zwlr_output_mode_v1::{self, ZwlrOutputModeV1},
};

#[derive(Clone, Default, Serialize, Deserialize)]
pub struct Mode {
    pub width: i32,
    pub height: i32,
    pub refresh: i32,
    pub preferred: bool,
}

#[derive(Clone, Default, Serialize)]
pub struct Output {
    pub connector: String,
    pub description: String,
    pub make: String,
    pub model: String,
    pub serial: String,
    pub enabled: bool,
    pub x: i32,
    pub y: i32,
    pub transform: u32,
    pub scale: f64,
    pub width: i32,
    pub height: i32,
    pub refresh: i32,
    pub modes: Vec<Mode>,
    pub identity: String,
}

#[derive(Default)]
struct Head {
    output: Output,
    modes: Vec<(ObjectId, Mode)>,
    current: Option<ObjectId>,
    gone: bool,
}

#[derive(Clone, Default)]
pub struct Window {
    pub identifier: String,
    pub app_id: String,
    pub title: String,
}

#[derive(Default)]
struct State {
    heads: Vec<(ObjectId, Head)>,
    done: bool,
    windows: Vec<(ObjectId, Window)>,
}

/// Asks in a thread of its own: a compositor that hangs must not hang us.
fn ask<T: Send + 'static>(question: fn() -> Result<T, String>) -> Res<T> {
    let (send, receive) = mpsc::channel();
    std::thread::spawn(move || send.send(question()));
    receive
        .recv_timeout(Duration::from_secs(4))
        .map_err(|_| "The compositor did not answer")?
        .map_err(Into::into)
}

fn connect() -> Result<(Connection, wayland_client::globals::GlobalList, EventQueue<State>), String> {
    let connection = Connection::connect_to_env().map_err(|_| "Cannot connect to the Wayland session")?;
    let (globals, queue) = registry_queue_init::<State>(&connection).map_err(|e| e.to_string())?;
    Ok((connection, globals, queue))
}

/// Every connected screen, the ones that are off too.
pub fn outputs() -> Res<Vec<Output>> {
    ask(|| {
        let (_connection, globals, mut queue) = connect()?;
        let _manager: ZwlrOutputManagerV1 = globals
            .bind(&queue.handle(), 1..=2, ())
            .map_err(|_| "Shale's output-management protocol is unavailable")?;
        let mut state = State::default();
        while !state.done {
            queue.blocking_dispatch(&mut state).map_err(|e| e.to_string())?;
        }
        let finish = |(_, head): (ObjectId, Head)| {
            let mut output = head.output;
            if let Some((_, mode)) = head.modes.iter().find(|(id, _)| Some(id) == head.current.as_ref()) {
                (output.width, output.height, output.refresh) = (mode.width, mode.height, mode.refresh);
            }
            output.modes = head.modes.into_iter().map(|(_, mode)| mode).collect();
            output
        };
        Ok(state.heads.into_iter().filter(|(_, h)| !h.gone).map(finish).collect())
    })
}

/// Every window with the identifier that `grim -T` takes, the newest first.
pub fn windows() -> Res<Vec<Window>> {
    ask(|| {
        let (_connection, globals, mut queue) = connect()?;
        let _list: ExtForeignToplevelListV1 =
            globals.bind(&queue.handle(), 1..=1, ()).map_err(|_| "The compositor has no window list")?;
        let mut state = State::default();
        for _ in 0..2 {
            queue.roundtrip(&mut state).map_err(|e| e.to_string())?;
        }
        Ok(state.windows.into_iter().rev().map(|(_, w)| w).filter(|w| !w.identifier.is_empty()).collect())
    })
}

impl State {
    fn head(&mut self, id: &ObjectId) -> &mut Head {
        let at = self.heads.iter().position(|(i, _)| i == id).unwrap_or_else(|| {
            let output = Output { scale: 1.0, ..Output::default() };
            self.heads.push((id.clone(), Head { output, ..Head::default() }));
            self.heads.len() - 1
        });
        &mut self.heads[at].1
    }
}

impl Dispatch<WlRegistry, GlobalListContents> for State {
    fn event(
        _: &mut Self,
        _: &WlRegistry,
        _: wl_registry::Event,
        _: &GlobalListContents,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}

impl Dispatch<ZwlrOutputManagerV1, ()> for State {
    fn event(
        state: &mut Self,
        _: &ZwlrOutputManagerV1,
        event: zwlr_output_manager_v1::Event,
        (): &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        match event {
            zwlr_output_manager_v1::Event::Head { head } => {
                state.head(&head.id());
            }
            zwlr_output_manager_v1::Event::Done { .. } | zwlr_output_manager_v1::Event::Finished => {
                state.done = true;
            }
            _ => {}
        }
    }

    event_created_child!(State, ZwlrOutputManagerV1, [
        zwlr_output_manager_v1::EVT_HEAD_OPCODE => (ZwlrOutputHeadV1, ()),
    ]);
}

impl Dispatch<ZwlrOutputHeadV1, ()> for State {
    fn event(
        state: &mut Self,
        proxy: &ZwlrOutputHeadV1,
        event: zwlr_output_head_v1::Event,
        (): &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        use zwlr_output_head_v1::Event;
        let head = state.head(&proxy.id());
        let out = &mut head.output;
        match event {
            Event::Name { name } => out.connector = name,
            Event::Description { description } => out.description = description,
            Event::Make { make } => out.make = make,
            Event::Model { model } => out.model = model,
            Event::SerialNumber { serial_number } => out.serial = serial_number,
            Event::Enabled { enabled } => out.enabled = enabled != 0,
            Event::Position { x, y } => (out.x, out.y) = (x, y),
            Event::Transform { transform } => out.transform = transform.into(),
            Event::Scale { scale } => out.scale = scale,
            Event::Mode { mode } => head.modes.push((mode.id(), Mode::default())),
            Event::CurrentMode { mode } => head.current = Some(mode.id()),
            Event::Finished => head.gone = true,
            _ => {}
        }
    }

    event_created_child!(State, ZwlrOutputHeadV1, [
        zwlr_output_head_v1::EVT_MODE_OPCODE => (ZwlrOutputModeV1, ()),
    ]);
}

impl Dispatch<ZwlrOutputModeV1, ()> for State {
    fn event(
        state: &mut Self,
        proxy: &ZwlrOutputModeV1,
        event: zwlr_output_mode_v1::Event,
        (): &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        let id = proxy.id();
        let mut modes = state.heads.iter_mut().flat_map(|(_, h)| &mut h.modes);
        let Some((_, mode)) = modes.find(|(i, _)| *i == id) else { return };
        match event {
            zwlr_output_mode_v1::Event::Size { width, height } => (mode.width, mode.height) = (width, height),
            zwlr_output_mode_v1::Event::Refresh { refresh } => mode.refresh = refresh,
            zwlr_output_mode_v1::Event::Preferred => mode.preferred = true,
            _ => {}
        }
    }
}

impl Dispatch<ExtForeignToplevelListV1, ()> for State {
    fn event(
        state: &mut Self,
        _: &ExtForeignToplevelListV1,
        event: ext_foreign_toplevel_list_v1::Event,
        (): &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        if let ext_foreign_toplevel_list_v1::Event::Toplevel { toplevel } = event {
            state.windows.push((toplevel.id(), Window::default()));
        }
    }

    event_created_child!(State, ExtForeignToplevelListV1, [
        ext_foreign_toplevel_list_v1::EVT_TOPLEVEL_OPCODE => (ExtForeignToplevelHandleV1, ()),
    ]);
}

impl Dispatch<ExtForeignToplevelHandleV1, ()> for State {
    fn event(
        state: &mut Self,
        proxy: &ExtForeignToplevelHandleV1,
        event: ext_foreign_toplevel_handle_v1::Event,
        (): &(),
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
        use ext_foreign_toplevel_handle_v1::Event;
        let id = proxy.id();
        let Some((_, window)) = state.windows.iter_mut().find(|(i, _)| *i == id) else { return };
        match event {
            Event::Identifier { identifier } => window.identifier = identifier,
            Event::AppId { app_id } => window.app_id = app_id,
            Event::Title { title } => window.title = title,
            _ => {}
        }
    }
}
