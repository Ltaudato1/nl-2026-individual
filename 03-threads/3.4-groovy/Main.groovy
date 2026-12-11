import java.nio.charset.StandardCharsets
import java.nio.file.Files
import java.nio.file.Path
import java.util.concurrent.Callable
import java.util.concurrent.Executors

class LogResult {
    List<String> intervals = []
    String error
}

static double finiteNumber(String text) {
    double number = Double.parseDouble(text)
    if (!Double.isFinite(number)) {
        throw new IllegalArgumentException('number must be finite')
    }
    return number
}

static LogResult scan(Path file, double limit) {
    def result = new LogResult()
    int lineNumber = 0

    try {
        def previous = null
        Files.newBufferedReader(file, StandardCharsets.UTF_8).withCloseable { reader ->
            String line
            while ((line = reader.readLine()) != null) {
                lineNumber++
                def fields = line.trim().split(/\s+/)
                if (fields.length != 3) {
                    throw new IllegalArgumentException('expected time, x and y')
                }

                double time = finiteNumber(fields[0])
                double x = finiteNumber(fields[1])
                double y = finiteNumber(fields[2])

                if (previous != null) {
                    double elapsed = time - previous[0]
                    if (elapsed <= 0 || !Double.isFinite(elapsed)) {
                        throw new IllegalArgumentException('time must strictly increase within a finite interval')
                    }
                    double speed = Math.hypot(x - previous[1], y - previous[2]) / elapsed * 3.6d
                    if (!Double.isFinite(speed)) {
                        throw new IllegalArgumentException('speed is out of range')
                    }
                    if (speed > limit) {
                        result.intervals.add("${previous[0]} -> ${time}: ${speed} km/h".toString())
                    }
                }
                previous = [time, x, y]
            }
        }
        if (lineNumber == 0) {
            throw new IllegalArgumentException('empty log')
        }
        return result
    } catch (IOException | IllegalArgumentException error) {
        return new LogResult(error: "${file}:${lineNumber}: ${error.message}".toString())
    }
}

static int run(String[] args) {
    if (args.length < 3) {
        System.err.println('usage: groovy Main.groovy LIMIT_KMH OUTPUT LOG [LOG ...]')
        return 2
    }
    double limit = finiteNumber(args[0])
    if (limit < 0) {
        throw new IllegalArgumentException('speed limit must be non-negative')
    }

    def output = Path.of(args[1])
    List<Path> logs = args.drop(2).collect { Path.of(it) }
    int workerCount = Math.min(4, logs.size())
    def executor = Executors.newFixedThreadPool(workerCount)
    def parallel
    try {
        def futures = logs.collect { file ->
            executor.submit({ scan(file, limit) } as Callable<LogResult>)
        }
        parallel = futures.collect { it.get() }
    } finally {
        executor.shutdown()
    }
    def sequential = logs.collect { scan(it, limit) }

    boolean invalid = false
    def report = new StringBuilder("limit: ${limit} km/h\n")
    logs.eachWithIndex { file, index ->
        LogResult actual = parallel[index]
        LogResult expected = sequential[index]
        if (actual.error != expected.error || actual.intervals != expected.intervals) {
            throw new IllegalStateException("parallel and sequential reports differ for ${file}")
        }

        report.append("\n${file}\n")
        if (actual.error != null) {
            report.append("error: ${actual.error}\n")
            invalid = true
        } else if (actual.intervals.isEmpty()) {
            report.append('no exceedances\n')
        } else {
            actual.intervals.each { report.append(it).append('\n') }
        }
    }

    Files.writeString(output, report.toString(), StandardCharsets.UTF_8)
    println "report: ${output}"
    println "workers: ${workerCount}"
    println 'sequential: OK'
    return invalid ? 1 : 0
}

try {
    System.exit(run(args))
} catch (Exception error) {
    System.err.println("error: ${error.message}")
    System.exit(1)
}
