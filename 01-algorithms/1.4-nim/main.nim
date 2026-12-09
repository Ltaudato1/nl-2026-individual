import std/[algorithm, strutils]

proc readTree(): seq[seq[int]] =
  let tokens = stdin.readAll().splitWhitespace()
  if tokens.len == 0:
    raise newException(ValueError, "expected the vertex count and edges")
  let size = parseInt(tokens[0])
  if size < 1:
    raise newException(ValueError, "expected at least one vertex")
  if tokens.len mod 2 == 0 or (tokens.len - 1) div 2 != size - 1:
    raise newException(ValueError, "expected exactly N-1 edges")

  result = newSeq[seq[int]](size)
  for i in countup(1, tokens.high, 2):
    let u = parseInt(tokens[i])
    let v = parseInt(tokens[i + 1])
    if u < 1 or v < 1 or u > size or v > size or u == v:
      raise newException(ValueError, "edges must join distinct vertices from 1 to N")
    result[u - 1].add(v - 1)
    result[v - 1].add(u - 1)

proc bfs(graph: seq[seq[int]], start: int): tuple[last: int, visited: int, parent: seq[int]] =
  var seen = newSeq[bool](graph.len)
  var queue = @[start]
  var head = 0
  result.parent = newSeq[int](graph.len)
  result.parent[start] = -1
  seen[start] = true
  while head < queue.len:
    let u = queue[head]
    inc head
    for v in graph[u]:
      if not seen[v]:
        seen[v] = true
        result.parent[v] = u
        queue.add(v)
  result.last = queue[^1]
  result.visited = queue.len

proc main() =
  let graph = readTree()
  let first = bfs(graph, 0)
  if first.visited != graph.len:
    raise newException(ValueError, "the edges do not form a tree")

  let second = bfs(graph, first.last)
  var path: seq[int]
  var vertex = second.last
  while vertex != -1:
    path.add(vertex + 1)
    vertex = second.parent[vertex]
  path.reverse()
  echo "length = ", path.len - 1
  echo "path = ", path.join(" ")

try:
  main()
except ValueError as problem:
  quit(problem.msg, QuitFailure)
