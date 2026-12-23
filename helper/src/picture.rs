//! Pictures: read, cut and make smaller.
use crate::sys::{self, Res};
use fast_image_resize::images::{Image, ImageRef};
use fast_image_resize::{FilterType, PixelType, ResizeAlg, ResizeOptions, Resizer};
use image::{ImageReader, RgbImage};
use md5::{Digest, Md5};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

const KINDS: [&str; 5] = ["png", "jpg", "jpeg", "webp", "avif"];

/// The pictures in a folder, sorted by name.
pub fn list(folder: &str) -> Vec<String> {
    let folder = if folder.len() > 1 { folder.trim_end_matches('/') } else { folder };
    let kind = |name: &str| {
        Path::new(name)
            .extension()
            .is_some_and(|e| KINDS.contains(&e.to_ascii_lowercase().to_string_lossy().as_ref()))
    };
    let path = |name: String| format!("{folder}/{name}");
    sys::names(folder).into_iter().filter(|n| kind(n)).map(path).filter(|p| Path::new(p).is_file()).collect()
}

pub fn md5(text: &str) -> String {
    let number = u128::from_be_bytes(Md5::digest(text.as_bytes()).into());
    format!("{number:032x}")
}

pub fn read(path: &str) -> Res<RgbImage> {
    if let Ok(picture) = ImageReader::open(path)?.with_guessed_format()?.decode() {
        return Ok(picture.into_rgb8());
    }
    // AVIF, and what else our own readers do not know.
    let out = Command::new("magick")
        .args([&format!("{path}[0]"), "-alpha", "off", "-depth", "8", "ppm:-"])
        .stderr(Stdio::null())
        .output()
        .map_err(|e| format!("magick: {e}"))?;
    Ok(image::load_from_memory(&out.stdout).map_err(|_| format!("{path}: not a picture"))?.into_rgb8())
}

/// A part of the picture (left, top, width, height) at the size `w` x `h`.
pub fn cut(picture: &RgbImage, part: (f64, f64, f64, f64), w: u32, h: u32) -> Res<RgbImage> {
    let from = ImageRef::new(picture.width(), picture.height(), picture.as_raw(), PixelType::U8x3)?;
    let mut to = Image::new(w, h, PixelType::U8x3);
    let options = ResizeOptions::new()
        .crop(part.0, part.1, part.2, part.3)
        .resize_alg(ResizeAlg::Convolution(FilterType::CatmullRom));
    Resizer::new().resize(&from, &mut to, &options)?;
    RgbImage::from_raw(w, h, to.into_vec()).ok_or_else(|| "wrong picture size".into())
}

/// A new file name beside `path`, for a file that is moved there when it is complete.
pub fn part(path: &Path) -> PathBuf {
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    path.with_file_name(format!(".{name}.{}", std::process::id()))
}
