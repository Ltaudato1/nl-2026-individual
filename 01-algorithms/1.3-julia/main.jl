function shortest_block(input::String)
    bytes = codeunits(input)
    n = length(bytes)
    prefix = zeros(Int, n)
    for i in 2:n
        matched = prefix[i - 1]
        while matched > 0 && bytes[i] != bytes[matched + 1]
            matched = prefix[matched]
        end
        if bytes[i] == bytes[matched + 1]
            matched += 1
        end
        prefix[i] = matched
    end

    period = n - prefix[n]
    block_length = n % period == 0 ? period : n
    return input[1:block_length], block_length, div(n, block_length)
end

input = readline()
if isempty(input) || !all(c -> 'a' <= c <= 'z' || 'A' <= c <= 'Z', input)
    println(stderr, "Expected a non-empty line containing only Latin letters.")
    exit(1)
end

block, block_length, repetitions = shortest_block(input)
println("block = ", block)
println("length = ", block_length)
println("repetitions = ", repetitions)
