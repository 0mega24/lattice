//! The pictures of the side screens, made from the wallpaper; the primary shows the wallpaper itself.
//!
//! `spans CACHE LAYOUT FRAMES LOOK IMAGE` draws one and prints the folder of its files. With a folder
//! in place of IMAGE it draws every picture in it, and prints for each the picture, a tab and its
//! folder. LAYOUT is `Span.layout` as JSON, FRAMES is `Config.wallpaperFrames`. LOOK is `horizon` (the
//! edge of the wallpaper stretched outwards, in low poly), `facets` (the wallpaper mirrored outwards,
//! breaking into low poly with the distance) or `mist` (the edge melting into soft light that gets
//! darker with the distance). Screen N of LAYOUT gets wall-N.png.
use crate::picture::{self, md5};
use crate::sys::Res;
use image::codecs::png::{CompressionType, FilterType, PngEncoder};
use image::{ImageEncoder, RgbImage};
use serde::Deserialize;
use serde_json::{Value, json};
use std::fs;
use std::io::{BufWriter, Write};
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

/// Raise it when the picture changes, so old files are drawn again.
const VERSION: u32 = 3;
/// Size of a triangle, in logical pixels.
const CELL: f64 = 80.0;
/// The part of the wallpaper that is stretched outwards.
const BAND: f64 = 0.28;
/// facets: distance from the primary to all low poly, in logical pixels.
const FADE: f32 = 200.0;
/// mist: blur, and the distances where it starts and is complete, in logical pixels.
const MIST: [(f32, f32, f32); 3] = [(23.0, 0.0, 200.0), (57.0, 260.0, 860.0), (126.0, 690.0, 1600.0)];
/// mist: how much darker, at which distance.
const DARK: (f32, f32) = (0.45, 2570.0);

type Pixel = [f32; 3];
/// Left, top, width, height.
type Area = [i32; 4];

#[derive(Deserialize)]
struct Layout {
    width: i32,
    height: i32,
    primary: Area,
    screens: Vec<Area>,
}

/// The part of the picture that the primary shows: `crop()` of frame.js.
fn cover(path: &str, w: i32, h: i32, frame: &Value) -> Res<RgbImage> {
    let picture = picture::read(path)?;
    let (iw, ih) = (f64::from(picture.width()), f64::from(picture.height()));
    let (sw, sh) = (f64::from(w), f64::from(h));
    let zoom = frame["zoom"].as_f64().filter(|z| *z != 0.0).unwrap_or(1.0).clamp(1.0, 4.0);
    let scale = (sw / iw).max(sh / ih) * zoom;
    let (cw, ch) = ((sw / scale).min(iw), (sh / scale).min(ih));
    let at = |key: &str, size: f64, part: f64| {
        (frame[key].as_f64().unwrap_or(0.5) * size - part / 2.0).clamp(0.0, size - part)
    };
    picture::cut(&picture, (at("x", iw, cw), at("y", ih, ch), cw, ch), w.unsigned_abs(), h.unsigned_abs())
}

/// For each pixel of one axis, the pixel of the wallpaper to take and the distance past its edge.
fn outside(length: i32, start: i32, size: i32, look: &str) -> Vec<(u32, f32)> {
    let one = |i: i32| {
        let p = i - start;
        let past = (-p).max(p - size + 1).max(0);
        let reach = f64::from(if p < 0 { start } else { length - start - size }.max(1));
        let inward = match look {
            "horizon" => f64::from(past) * BAND * f64::from(size) / reach,
            _ => f64::from(past) * BAND,
        } as i32;
        let from = match p {
            _ if look == "facets" => {
                let t = p.rem_euclid(2 * size);
                t.min(2 * size - 1 - t)
            }
            p if p < 0 => inward,
            p if p >= size => size - 1 - inward,
            p => p,
        };
        (from.clamp(0, size - 1).unsigned_abs(), past as f32)
    };
    (0..length).map(one).collect()
}

/// The wallpaper carried on over all screens.
struct Wide {
    paper: RgbImage,
    columns: Vec<(u32, f32)>,
    rows: Vec<(u32, f32)>,
}

impl Wide {
    fn at(&self, x: i32, y: i32) -> Pixel {
        let inside = |i: i32, list: &[(u32, f32)]| list[(i.max(0) as usize).min(list.len() - 1)].0;
        self.paper.get_pixel(inside(x, &self.columns), inside(y, &self.rows)).0.map(f32::from)
    }
}

fn mix(a: Pixel, b: Pixel, k: f32) -> Pixel {
    std::array::from_fn(|c| a[c] + (b[c] - a[c]) * k)
}

/// Numbers that look random and are the same for the same wallpaper.
struct Random(u64);

impl Random {
    /// From -1 to 1.
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        ((z ^ (z >> 31)) >> 11) as f64 / (1_u64 << 52) as f64 - 1.0
    }
}

struct Triangle {
    corners: [(i32, i32); 3],
    colour: Pixel,
}

fn triangles(wide: &Wide, seed: u64) -> Vec<Triangle> {
    let mut random = Random(seed);
    let steps = |length: usize| -1..=(length as f64 / CELL) as i32 + 1;
    let mut points = Vec::new();
    for y in steps(wide.rows.len()) {
        for x in steps(wide.columns.len()) {
            let mut place = |i: i32| (f64::from(i) + 0.42 * random.next()) * CELL;
            points.push(delaunator::Point { x: place(x), y: place(y) });
        }
    }
    let mesh = delaunator::triangulate(&points).triangles;
    let build = |corners: &[usize; 3]| {
        let corner = |i: usize| (points[corners[i]].x.round() as i32, points[corners[i]].y.round() as i32);
        let corners = [corner(0), corner(1), corner(2)];
        let middle = |f: fn(&(i32, i32)) -> i32| corners.iter().map(f).sum::<i32>() / 3;
        let limit = |v: i32, list: &[(u32, f32)]| v.clamp(0, list.len() as i32 - 1);
        let (mx, my) = (limit(middle(|c| c.0), &wide.columns), limit(middle(|c| c.1), &wide.rows));
        // The mean colour around the middle; every fourth pixel is enough.
        let mut sum = [0.0; 3];
        for y in (-20..20).step_by(4) {
            for x in (-20..20).step_by(4) {
                let p = wide.at(mx + x, my + y);
                sum = std::array::from_fn(|c| sum[c] + p[c] / 100.0);
            }
        }
        let light = 1.0 + 0.07 * random.next() as f32;
        Triangle { corners, colour: sum.map(|v| (v * light).min(255.0)) }
    };
    mesh.as_chunks().0.iter().map(build).collect()
}

/// Fills the pixels of a triangle, those on its edge too.
fn fill(out: &mut [Pixel], area: Area, triangle: &Triangle) {
    let [left, top, width, height] = area;
    let c = triangle.corners;
    let (low, high) = (c[0].1.min(c[1].1).min(c[2].1), c[0].1.max(c[1].1).max(c[2].1));
    for y in low.max(top)..=high.min(top + height - 1) {
        let (mut from, mut to) = (f64::MAX, f64::MIN);
        for (a, b) in [(c[0], c[1]), (c[1], c[2]), (c[2], c[0])] {
            if y < a.1.min(b.1) || y > a.1.max(b.1) {
                continue;
            }
            let ends = if a.1 == b.1 {
                [f64::from(a.0), f64::from(b.0)]
            } else {
                [f64::from(a.0) + f64::from(b.0 - a.0) * f64::from(y - a.1) / f64::from(b.1 - a.1); 2]
            };
            (from, to) = (from.min(ends[0]).min(ends[1]), to.max(ends[0]).max(ends[1]));
        }
        let (from, to) = ((from.round() as i32).max(left), (to.round() as i32).min(left + width - 1));
        if from <= to {
            let row = ((y - top) * width - left) as isize;
            let index = |x: i32| (row + x as isize) as usize;
            out[index(from)..=index(to)].fill(triangle.colour);
        }
    }
}

fn faceted(wide: &Wide, area: Area, mesh: &[Triangle], look: &str) -> Vec<Pixel> {
    let [left, top, width, height] = area;
    let place = |i: usize| (left + i as i32 % width, top + i as i32 / width);
    let mut out: Vec<Pixel> =
        (0..(width * height) as usize).map(|i| wide.at(place(i).0, place(i).1)).collect();
    for triangle in mesh {
        fill(&mut out, area, triangle);
    }
    if look == "facets" {
        for (i, pixel) in out.iter_mut().enumerate() {
            let (x, y) = place(i);
            let far = wide.columns[x as usize].1.max(wide.rows[y as usize].1) / FADE;
            if far < 1.0 {
                *pixel = mix(wide.at(x, y), *pixel, far);
            }
        }
    }
    out
}

/// A picture at a quarter of the size.
struct Soft {
    width: usize,
    height: usize,
    pixels: Vec<Pixel>,
}

impl Soft {
    fn new(wide: &Wide) -> Self {
        let (width, height) = (wide.columns.len().div_ceil(4), wide.rows.len().div_ceil(4));
        let mean = |i: usize| {
            let (x, y) = ((i % width * 4) as i32, (i / width * 4) as i32);
            let mut sum = [0.0; 3];
            for n in 0..16 {
                let p = wide.at(x + n % 4, y + n / 4);
                sum = std::array::from_fn(|c| sum[c] + p[c] / 16.0);
            }
            sum
        };
        Self { width, height, pixels: (0..width * height).map(mean).collect() }
    }

    /// The same picture on its side, with the mean of `2 * radius + 1` pixels along each row.
    fn swept(&self, radius: usize) -> Self {
        let mut pixels = vec![[0.0; 3]; self.pixels.len()];
        let part = 1.0 / (2 * radius + 1) as f64;
        for (y, row) in self.pixels.chunks_exact(self.width).enumerate() {
            let at = |i: isize| row[i.clamp(0, self.width as isize - 1) as usize].map(f64::from);
            let radius = radius as isize;
            let mut sum = [0.0_f64; 3];
            for i in -radius..=radius {
                let p = at(i);
                sum = std::array::from_fn(|c| sum[c] + p[c]);
            }
            for x in 0..self.width {
                pixels[x * self.height + y] = sum.map(|v| (v * part) as f32);
                let (new, old) = (at(x as isize + radius + 1), at(x as isize - radius));
                sum = std::array::from_fn(|c| sum[c] + new[c] - old[c]);
            }
        }
        Self { width: self.height, height: self.width, pixels }
    }

    /// Close to a Gaussian blur: three times a mean over a box.
    fn blurred(&self, sigma: f32) -> Self {
        let radius = (((4.0 * sigma * sigma + 1.0).sqrt() - 1.0) / 2.0).round() as usize;
        let once = |s: &Self| s.swept(radius).swept(radius);
        once(&once(&once(self)))
    }

    fn at(&self, x: f32, y: f32) -> Pixel {
        let (x, y) = ((x + 0.5) / 4.0 - 0.5, (y + 0.5) / 4.0 - 0.5);
        let (x, y) = (x.clamp(0.0, self.width as f32 - 1.0), y.clamp(0.0, self.height as f32 - 1.0));
        let (left, top) = (x as usize, y as usize);
        let (right, bottom) = ((left + 1).min(self.width - 1), (top + 1).min(self.height - 1));
        let get = |x: usize, y: usize| self.pixels[y * self.width + x];
        let across = x.fract();
        let (above, below) = (
            mix(get(left, top), get(right, top), across),
            mix(get(left, bottom), get(right, bottom), across),
        );
        mix(above, below, y.fract())
    }
}

fn misty(wide: &Wide, area: Area, soft: &[Soft]) -> Vec<Pixel> {
    let [left, top, width, height] = area;
    let mut out = Vec::with_capacity((width * height) as usize);
    for y in top..top + height {
        for x in left..left + width {
            let far = wide.columns[x as usize].1.hypot(wide.rows[y as usize].1);
            let mut pixel = wide.at(x, y);
            for (soft, (_, start, end)) in soft.iter().zip(MIST) {
                let k = ((far - start) / (end - start)).clamp(0.0, 1.0);
                if k > 0.0 {
                    pixel = mix(pixel, soft.at(x as f32, y as f32), k);
                }
            }
            let light = 1.0 - DARK.0 * (far / DARK.1).min(1.0).powf(1.1);
            out.push(pixel.map(|v| v * light));
        }
    }
    out
}

fn save(path: &Path, width: i32, height: i32, pixels: &[Pixel]) -> Res {
    let bytes: Vec<u8> = pixels.iter().flatten().map(|v| *v as u8).collect();
    let mut file = BufWriter::new(fs::File::create(path)?);
    PngEncoder::new_with_quality(&mut file, CompressionType::Fast, FilterType::Sub).write_image(
        &bytes,
        width.unsigned_abs(),
        height.unsigned_abs(),
        image::ExtendedColorType::Rgb8,
    )?;
    Ok(file.flush()?)
}

fn draw(path: &str, cache: &Path, layout: &Layout, frames: &Value, look: &str) -> Res<PathBuf> {
    let name = path.rsplit('/').next().unwrap_or_default();
    let frame = if frames[path].is_null() { &frames[name] } else { &frames[path] };
    let time = fs::metadata(path)?.modified()?.duration_since(UNIX_EPOCH).unwrap_or_default().as_nanos();
    let out = cache.join(md5(&json!([VERSION, path, time.to_string(), frame, look]).to_string()));
    if out.is_dir() {
        return Ok(out);
    }
    let [px, py, pw, ph] = layout.primary;
    let wide = Wide {
        paper: cover(path, pw, ph, frame)?,
        columns: outside(layout.width, px, pw, look),
        rows: outside(layout.height, py, ph, look),
    };
    let (mut soft, mut mesh) = (Vec::new(), Vec::new());
    if look == "mist" {
        let small = Soft::new(&wide);
        soft = MIST.map(|(blur, _, _)| small.blurred(blur / 4.0)).into();
    } else {
        mesh = triangles(&wide, u64::from_str_radix(&md5(path)[..8], 16)?);
    }
    let part = picture::part(&out);
    fs::create_dir_all(&part)?;
    let draw = || -> Res {
        for (n, area) in layout.screens.iter().enumerate() {
            let pixels =
                if look == "mist" { misty(&wide, *area, &soft) } else { faceted(&wide, *area, &mesh, look) };
            save(&part.join(format!("wall-{}.png", n + 1)), area[2], area[3], &pixels)?;
        }
        // Moved when it is complete. The same picture from a run at the same time is as good.
        fs::rename(&part, &out).or_else(|e| if out.is_dir() { Ok(()) } else { Err(e.into()) })
    };
    let done = draw();
    let _ = fs::remove_dir_all(&part);
    done.map(|()| out)
}

pub fn run(args: &[&str]) -> Res {
    let [root, layout, frames, look, path] = args else {
        return Err("usage: run spans CACHE LAYOUT FRAMES LOOK IMAGE|FOLDER".into());
    };
    // One folder per layout of the screens; the two used last stay.
    let cache = Path::new(root).join(md5(layout));
    fs::create_dir_all(&cache)?;
    fs::File::open(&cache)?.set_modified(std::time::SystemTime::now())?;
    let mut folders: Vec<_> =
        fs::read_dir(root)?.flatten().map(|e| e.path()).filter(|p| p.is_dir()).collect();
    folders.sort_by_key(|p| std::cmp::Reverse(fs::metadata(p).and_then(|m| m.modified()).ok()));
    for old in folders.iter().skip(2) {
        let _ = fs::remove_dir_all(old);
    }
    let (layout, frames): (Layout, Value) = (serde_json::from_str(layout)?, serde_json::from_str(frames)?);
    if !Path::new(path).is_dir() {
        println!("{}", draw(path, &cache, &layout, &frames, look)?.display());
        return Ok(());
    }
    for path in picture::list(path) {
        match draw(&path, &cache, &layout, &frames, look) {
            Ok(folder) => println!("{path}\t{}", folder.display()),
            Err(error) => eprintln!("spans: {path}: {error}"),
        }
    }
    Ok(())
}
