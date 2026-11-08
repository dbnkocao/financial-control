# Each entry is [ method, factory, *traits, attributes ], e.g. [ "create", "user", { "email_address" => "a@b.c" } ].
Array.wrap(command_options).map do |factory_options|
  factory_method = factory_options.shift
  CypressOnRails::SmartFactoryWrapper.public_send(factory_method, *factory_options)
end
