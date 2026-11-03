;; extends

; Keep normal Rust macro highlighting without reparsing SQLx query strings as Rust.
(
 (macro_invocation
  macro: [
   (scoped_identifier name: (_) @_name)
   (identifier) @_name
  ] @_macro
  (token_tree) @injection.content)
 (#not-any-of? @_name "slint" "html" "json" "xml")
 (#not-match? @_macro
  "^sqlx::(query|query_as|query_as_unchecked|query_scalar|query_scalar_unchecked|query_unchecked)$")
 (#set! injection.language "rust")
 (#set! injection.include-children)
)

; Injects SQL into sqlx macros with raw or regular string literals.
(
 (macro_invocation
  (scoped_identifier
   path: (identifier) @_path
   name: (identifier) @_name)
  (token_tree
   [
    (raw_string_literal (string_content) @injection.content)
    (string_literal (string_content) @injection.content)
   ]))
 (#eq? @_path "sqlx")
 (#match? @_name
  "^(query|query_as|query_as_unchecked|query_scalar|query_scalar_unchecked|query_unchecked)$")
 (#set! injection.language "sql")
)
