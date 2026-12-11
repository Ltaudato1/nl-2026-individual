open System
open System.IO
open System.Threading

let readImage path =
    let rows = File.ReadAllLines path
    if rows.Length = 0 || rows.[0].Length = 0 then
        failwithf "%s: empty image" path

    let width = rows.[0].Length
    rows
    |> Array.mapi (fun row pixels ->
        if pixels.Length <> width || Seq.exists (fun pixel -> pixel <> '0' && pixel <> '1') pixels then
            failwithf "%s:%d: expected %d pixels (0 or 1)" path (row + 1) width
        pixels)

let detectContour (image: string array) =
    let height = image.Length
    let width = image.[0].Length
    let isWhite row col =
        row < 0 || col < 0 || row >= height || col >= width || image.[row].[col] = '0'

    Array.init height (fun row ->
        Array.init width (fun col ->
            if image.[row].[col] = '1' &&
               (isWhite (row - 1) col || isWhite (row + 1) col ||
                isWhite row (col - 1) || isWhite row (col + 1)) then
                '1'
            else
                '0')
        |> fun pixels -> String(pixels))

let run outputDir (paths: string array) =
    let images = Array.map readImage paths
    let workerCount = min 4 images.Length
    let results: string array array = Array.zeroCreate images.Length
    let failures: exn option array = Array.create workerCount None

    let workers =
        Array.init workerCount (fun worker ->
            Thread(ThreadStart(fun () ->
                try
                    for index in worker .. workerCount .. images.Length - 1 do
                        results.[index] <- detectContour images.[index]
                with error ->
                    failures.[worker] <- Some error)))

    for worker in workers do
        worker.Start()

    for worker in workers do
        worker.Join()

    match Array.tryPick id failures with
    | Some error -> raise error
    | None -> ()

    if results <> Array.map detectContour images then
        failwith "parallel and sequential contours differ"

    Directory.CreateDirectory outputDir |> ignore
    results
    |> Array.iteri (fun index contour ->
        let destination = Path.Combine(outputDir, sprintf "%02d-contour.txt" (index + 1))
        File.WriteAllLines(destination, contour)
        printfn "%s -> %s" paths.[index] destination)
    printfn "workers: %d" workerCount
    printfn "sequential: OK"

match fsi.CommandLineArgs |> Array.skip 1 with
| [||] | [| _ |] ->
    eprintfn "usage: dotnet fsi Main.fsx OUTPUT_DIR IMAGE [IMAGE ...]"
    exit 2
| args ->
    try
        run args.[0] args.[1..]
    with error ->
        eprintfn "error: %s" error.Message
        exit 1
