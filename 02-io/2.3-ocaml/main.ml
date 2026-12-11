module Sections = Map.Make (String)

exception Input_error of string

let invalid path line message =
  raise (Input_error (Printf.sprintf "%s:%d: %s" path line message))

let decimal text =
  text <> "" && String.for_all (fun c -> c >= '0' && c <= '9') text

let section_id path line text =
  if not (List.for_all decimal (String.split_on_char '.' text)) then
    invalid path line "expected a section number such as 2.1";
  text

let page_number path line text =
  match int_of_string_opt text with
  | Some page when decimal text && page > 0 -> page
  | _ -> invalid path line "expected a positive page number"

let strip_cr text =
  let length = String.length text in
  if length > 0 && text.[length - 1] = '\r' then String.sub text 0 (length - 1)
  else text

let read_lines path initial step =
  In_channel.with_open_text path (fun channel ->
      let rec loop line state =
        match In_channel.input_line channel with
        | None -> state
        | Some text -> loop (line + 1) (step state line (strip_cr text))
      in
      loop 1 initial)

let save_section table duplicates id page line =
  if Sections.mem id table then (table, (id, line) :: duplicates)
  else (Sections.add id page table, duplicates)

let read_contents path =
  read_lines path (Sections.empty, []) (fun (table, duplicates) line text ->
      if String.trim text = "" then (table, duplicates)
      else
        match String.split_on_char '\t' text with
        | [ id; page ] ->
            let id = section_id path line id in
            let page = page_number path line page in
            save_section table duplicates id page line
        | _ -> invalid path line "expected section number and page separated by a tab")

let read_document path =
  let _, table, duplicates =
    read_lines path (None, Sections.empty, [])
      (fun (current_page, table, duplicates) line text ->
        let text = String.trim text in
        if String.starts_with ~prefix:"@page " text then
          let page = String.sub text 6 (String.length text - 6) in
          (Some (page_number path line page), table, duplicates)
        else if String.starts_with ~prefix:"@section " text then
          let id = String.sub text 9 (String.length text - 9) |> section_id path line in
          match current_page with
          | None -> invalid path line "section appears before a page marker"
          | Some page ->
              let table, duplicates = save_section table duplicates id page line in
              (current_page, table, duplicates)
        else if text = "@page" || text = "@section" then
          invalid path line "empty marker"
        else (current_page, table, duplicates))
  in
  (table, duplicates)

let write_report path (contents, contents_duplicates) (document, document_duplicates) =
  Out_channel.with_open_text path (fun report ->
      let mismatched = ref 0 and missing = ref 0 and unlisted = ref 0 in
      List.iter (fun (id, line) -> Printf.fprintf report "DUPLICATE_CONTENTS\t%s\tline=%d\n" id line)
        (List.rev contents_duplicates);
      List.iter (fun (id, line) -> Printf.fprintf report "DUPLICATE_DOCUMENT\t%s\tline=%d\n" id line)
        (List.rev document_duplicates);
      Sections.iter (fun id expected ->
          match Sections.find_opt id document with
          | None ->
              incr missing;
              Printf.fprintf report "MISSING\t%s\tcontents=%d\n" id expected
          | Some actual when actual <> expected ->
              incr mismatched;
              Printf.fprintf report "PAGE_MISMATCH\t%s\tcontents=%d\tdocument=%d\n" id expected actual
          | Some _ -> ()) contents;
      Sections.iter (fun id actual ->
          if not (Sections.mem id contents) then (
            incr unlisted;
            Printf.fprintf report "UNLISTED\t%s\tdocument=%d\n" id actual
          )) document;
      let summary = Printf.sprintf "mismatched=%d missing=%d unlisted=%d duplicate_contents=%d duplicate_document=%d"
          !mismatched !missing !unlisted (List.length contents_duplicates) (List.length document_duplicates) in
      Printf.fprintf report "%s\n" summary;
      summary)

let () =
  try
    match Sys.argv with
    | [| _; contents; document; report |] ->
        let contents = read_contents contents in
        let document = read_document document in
        print_endline (write_report report contents document)
    | _ -> raise (Input_error "usage: ocaml main.ml contents.tsv document.txt report.txt")
  with
  | Input_error message | Sys_error message ->
      prerr_endline message;
      exit 1
