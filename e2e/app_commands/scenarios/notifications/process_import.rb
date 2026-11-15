# Runs the import the way ImportJob does, after the page is already subscribed to the bell.
Imports::Process.new(Import.find(command_options.fetch("import_id"))).call

{}
