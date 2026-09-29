# Caps how long any single Regexp#match can run, so a badly written ImportFormat
# pattern can never hang the ImportJob worker (Key decision 5, .design/formatos-de-importacao.md).
Regexp.timeout = 2
