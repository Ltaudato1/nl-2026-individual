use std::io::{self, Read};
use std::str::{FromStr, SplitWhitespace};
use std::thread;

type Point = (f64, f64);

struct Line {
    a: f64,
    b: f64,
    c: f64,
}

fn next<T: FromStr>(tokens: &mut SplitWhitespace<'_>, name: &str) -> Result<T, String> {
    tokens.next().ok_or_else(|| format!("missing {name}"))?
        .parse().map_err(|_| format!("invalid {name}"))
}

fn number(tokens: &mut SplitWhitespace<'_>, name: &str) -> Result<f64, String> {
    let value = next::<f64>(tokens, name)?;
    if value.is_finite() {
        Ok(value)
    } else {
        Err(format!("{name} must be finite"))
    }
}

fn nearby(points: &[Point], line: &Line, radius: f64) -> Vec<usize> {
    points.iter().enumerate()
        .filter(|&(_, &(x, y))| (line.a * x + line.b * y + line.c).abs() <= radius)
        .map(|(index, _)| index + 1)
        .collect()
}

fn run() -> Result<(), String> {
    let mut input = String::new();
    io::stdin().read_to_string(&mut input).map_err(|error| error.to_string())?;
    let mut tokens = input.split_whitespace();
    let radius = number(&mut tokens, "radius")?;
    if radius < 0.0 {
        return Err("radius must be non-negative".into());
    }

    let point_count: usize = next(&mut tokens, "point count")?;
    let mut points = Vec::new();
    for _ in 0..point_count {
        let x = number(&mut tokens, "x")?;
        let y = number(&mut tokens, "y")?;
        if x.abs() > 1e100 || y.abs() > 1e100 {
            return Err("coordinate magnitude must not exceed 1e100".into());
        }
        points.push((x, y));
    }

    let line_count: usize = next(&mut tokens, "line count")?;
    if line_count == 0 {
        return Err("at least one line is required".into());
    }
    let mut lines = Vec::new();
    for index in 1..=line_count {
        let a = number(&mut tokens, "a")?;
        let b = number(&mut tokens, "b")?;
        let c = number(&mut tokens, "c")?;
        let scale = a.abs().max(b.abs());
        if scale == 0.0 {
            return Err(format!("line {index}: a and b are both zero"));
        }
        let a = a / scale;
        let b = b / scale;
        let norm = a.hypot(b);
        // Divide by the norm first so rescaling does not overflow a finite offset.
        lines.push(Line { a: a / norm, b: b / norm, c: (c / norm) / scale });
    }
    if tokens.next().is_some() {
        return Err("unexpected extra input".into());
    }

    let workers = thread::available_parallelism().map_or(2, |count| count.get())
        .clamp(2, 32).min(lines.len());
    let parallel = thread::scope(|scope| {
        let handles: Vec<_> = (0..workers).map(|worker| {
            let points = &points;
            let lines = &lines;
            let start = worker * lines.len() / workers;
            let end = (worker + 1) * lines.len() / workers;
            scope.spawn(move || {
                lines[start..end].iter().map(|line| nearby(points, line, radius))
                    .collect::<Vec<_>>()
            })
        }).collect();

        let mut results = Vec::new();
        for handle in handles {
            results.extend(handle.join().map_err(|_| "worker failed".to_owned())?);
        }
        Ok::<_, String>(results)
    })?;

    let sequential: Vec<_> = lines.iter().map(|line| nearby(&points, line, radius)).collect();
    if parallel != sequential {
        return Err("parallel and sequential results differ".into());
    }
    for (index, matches) in parallel.iter().enumerate() {
        print!("line {}:", index + 1);
        for point in matches {
            print!(" {point}");
        }
        println!();
    }
    println!("workers: {workers}");
    println!("sequential: OK");
    Ok(())
}

fn main() {
    if let Err(error) = run() {
        eprintln!("error: {error}");
        std::process::exit(1);
    }
}
