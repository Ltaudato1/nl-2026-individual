import core.thread : Thread;
import std.algorithm.comparison : max, min;
import std.conv : to;
import std.exception : enforce;
import std.file : readText;
import std.math : abs, isFinite;
import std.stdio : stderr, writeln, writefln;
import std.string : splitLines, strip;

struct Parser {
    string source;
    size_t position;

    void skipWhitespace() {
        while (position < source.length &&
               (source[position] == ' ' || source[position] == '\t')) {
            ++position;
        }
    }

    bool take(char expected) {
        skipWhitespace();
        if (position == source.length || source[position] != expected) {
            return false;
        }
        ++position;
        return true;
    }

    double resistance(uint depth = 0) {
        skipWhitespace();
        enforce(depth <= 128, "nesting exceeds 128 levels");
        enforce(position < source.length, "expected a resistor or connection");
        char kind = source[position];

        if (kind == 'S' || kind == 'P') {
            ++position;
            enforce(take('('), "expected '('");
            double result = resistance(depth + 1);
            enforce(take(','), "connection requires at least two elements");
            do {
                double next = resistance(depth + 1);
                if (kind == 'S') {
                    result += next;
                } else {
                    double smaller = min(result, next);
                    double larger = max(result, next);
                    result = smaller / (1.0 + smaller / larger);
                }
                enforce(isFinite(result) && result > 0, "resistance out of range");
            } while (take(','));
            enforce(take(')'), "expected ')'");
            return result;
        }

        size_t start = position;
        while (position < source.length) {
            char current = source[position];
            if (current == ' ' || current == '\t' || current == ',' || current == ')') {
                break;
            }
            ++position;
        }
        enforce(position > start, "expected a resistance");
        double value = source[start .. position].to!double;
        enforce(isFinite(value) && value > 0, "resistance must be positive and finite");
        return value;
    }
}

struct Calculation {
    double ohms;
    string error;
}

Calculation calculate(string circuit) {
    try {
        Parser parser = Parser(circuit, 0);
        double value = parser.resistance();
        parser.skipWhitespace();
        enforce(parser.position == circuit.length, "unexpected trailing input");
        return Calculation(value, null);
    } catch (Exception error) {
        return Calculation(0, error.msg);
    }
}

Thread startWorker(string[] circuits, Calculation[] results, size_t worker, size_t count) {
    auto thread = new Thread({
        for (size_t index = worker; index < circuits.length; index += count) {
            results[index] = calculate(circuits[index]);
        }
    });
    thread.start();
    return thread;
}

int main(string[] args) {
    if (args.length != 2) {
        stderr.writeln("usage: circuits INPUT");
        return 2;
    }
    try {
        string[] circuits;
        foreach (line; readText(args[1]).splitLines()) {
            if (line.strip().length != 0) {
                circuits ~= line;
            }
        }
        enforce(circuits.length > 0, "input contains no circuits");
        immutable size_t workers = min(cast(size_t) 4, circuits.length);
        auto results = new Calculation[circuits.length];
        Thread[] threads;

        try {
            foreach (worker; 0 .. workers) {
                threads ~= startWorker(circuits, results, worker, workers);
            }
        } finally {
            foreach (thread; threads) {
                thread.join();
            }
        }

        bool invalid = false;
        foreach (index, result; results) {
            Calculation sequential = calculate(circuits[index]);
            if (result.error != sequential.error ||
                abs(result.ohms - sequential.ohms) > 1e-9 * max(result.ohms, sequential.ohms)) {
                stderr.writefln("circuit %s: sequential check failed", index + 1);
                return 1;
            }
            if (result.error.length != 0) {
                writefln("circuit %s: error: %s", index + 1, result.error);
                invalid = true;
            } else {
                writefln("circuit %s: %.12g ohm", index + 1, result.ohms);
            }
        }
        writefln("workers: %s", workers);
        writeln("sequential: OK");
        return invalid ? 1 : 0;
    } catch (Exception error) {
        stderr.writeln("error: ", error.msg);
        return 1;
    }
}
