//! The pictures of the wallpaper picker, and what their colors are.
use crate::picture;
use crate::sys::Res;
use image::codecs::jpeg::JpegEncoder;
use std::fs;
use std::io::{BufWriter, Write};
use std::path::Path;
use std::sync::atomic::{AtomicUsize, Ordering};

const SIZE: (u32, u32) = (960, 600);
const COLOURS: usize = 16;

/// The mean colors of a picture with the number of pixels each stands for, most first. Median cut:
/// the box with the widest spread is cut in two, until there are enough.
fn colours(pixels: Vec<[u8; 3]>) -> Vec<(usize, [u8; 3])> {
    let spread = |set: &[[u8; 3]]| {
        let of = |c: usize| {
            let (low, high) = set.iter().fold((255, 0), |(l, h), p| (p[c].min(l), p[c].max(h)));
            (u8::saturating_sub(high, low), c)
        };
        (0..3).map(of).max().unwrap_or_default()
    };
    let mut boxes = vec![pixels];
    while boxes.len() < COLOURS {
        let widest = |b: &Vec<[u8; 3]>| f64::from(spread(b).0) * (b.len() as f64).sqrt();
        let Some(at) = (0..boxes.len()).max_by(|a, b| widest(&boxes[*a]).total_cmp(&widest(&boxes[*b])))
        else {
            break;
        };
        let (width, channel) = spread(&boxes[at]);
        if width == 0 {
            break;
        }
        let mut low = boxes.swap_remove(at);
        // At the mean, so a small spot of a strong color gets a box of its own.
        let mean = low.iter().map(|p| usize::from(p[channel])).sum::<usize>() / low.len();
        let high;
        (low, high) = low.into_iter().partition(|p| usize::from(p[channel]) <= mean);
        boxes.extend([low, high]);
    }
    let mean = |set: &Vec<[u8; 3]>| {
        let of = |c: usize| (set.iter().map(|p| usize::from(p[c])).sum::<usize>() / set.len().max(1)) as u8;
        (set.len(), [of(0), of(1), of(2)])
    };
    let mut out: Vec<_> = boxes.iter().map(mean).collect();
    out.sort_by_key(|(count, _)| std::cmp::Reverse(*count));
    out
}

/// "WIDTH HEIGHT<tab>COUNT#RRGGBB COUNT#RRGGBB ...", after the small picture is written.
fn build(file: &str, thumb: &Path) -> Res<String> {
    let whole = picture::read(file)?;
    let (w, h) = (f64::from(whole.width()), f64::from(whole.height()));
    let scale = (f64::from(SIZE.0) / w).max(f64::from(SIZE.1) / h);
    let (cw, ch) = (f64::from(SIZE.0) / scale, f64::from(SIZE.1) / scale);
    let small = picture::cut(&whole, ((w - cw) / 2.0, (h - ch) / 2.0, cw, ch), SIZE.0, SIZE.1)?;
    let part = picture::part(thumb);
    let mut out = BufWriter::new(fs::File::create(&part)?);
    JpegEncoder::new_with_quality(&mut out, 88).encode_image(&small)?;
    out.flush()?;
    fs::rename(part, thumb)?;
    let tiny = picture::cut(&small, (0.0, 0.0, f64::from(SIZE.0), f64::from(SIZE.1)), 96, 60)?;
    let list = colours(tiny.pixels().map(|p| p.0).collect());
    let list: Vec<String> = list.iter().map(|(n, [r, g, b])| format!("{n}#{r:02X}{g:02X}{b:02X}")).collect();
    Ok(format!("{} {}\t{}", whole.width(), whole.height(), list.join(" ")))
}

fn facts(file: &str, dir: &Path) -> Res<String> {
    let thumb = dir.join(format!("{}.jpg", picture::md5(file)));
    let text = thumb.with_extension("jpg.txt");
    let time = |path: &Path| fs::metadata(path).and_then(|m| m.modified()).ok();
    if time(&thumb) > time(Path::new(file))
        && let Ok(facts) = fs::read_to_string(&text)
        && !facts.is_empty()
    {
        return Ok(facts.trim_end().to_owned());
    }
    let facts = build(file, &thumb)?;
    // Written last: a run that was stopped starts this picture again.
    fs::write(text, format!("{facts}\n"))?;
    Ok(facts)
}

/// `thumbs DIR FOLDER|FILE ...` builds what is missing or older than its picture, four at a time, and prints
/// the facts, a tab and the path for each as it is ready.
pub fn run(args: &[&str]) -> Res {
    let [dir, places @ ..] = args else { return Err("usage: run thumbs DIR FOLDER|FILE ...".into()) };
    let dir = Path::new(dir);
    fs::create_dir_all(dir)?;
    let _ = rustix::process::nice(10);
    let of = |place: &&str| {
        if Path::new(place).is_file() { vec![(*place).to_owned()] } else { picture::list(place) }
    };
    let files: Vec<String> = places.iter().flat_map(of).collect();
    let next = AtomicUsize::new(0);
    std::thread::scope(|s| {
        for _ in 0..4 {
            s.spawn(|| {
                while let Some(file) = files.get(next.fetch_add(1, Ordering::Relaxed)) {
                    match facts(file, dir) {
                        Ok(facts) => println!("{facts}\t{file}"),
                        Err(error) => eprintln!("thumbs: {error}"),
                    }
                }
            });
        }
    });
    Ok(())
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_small_strong_colour_is_kept() {
        let mut pixels = vec![[20, 20, 30]; 5000];
        pixels.extend(vec![[24, 22, 34]; 700]);
        pixels.extend(vec![[250, 40, 40]; 60]);
        let found = super::colours(pixels);
        assert_eq!(found[0], (5000, [20, 20, 30]));
        assert!(found.contains(&(60, [250, 40, 40])));
    }
}
