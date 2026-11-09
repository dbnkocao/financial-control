connection = ActiveRecord::Base.connection
connection.truncate_tables(*(connection.tables - %w[ schema_migrations ar_internal_metadata ]))

# Rate limits of sign in and password reset live in the cache.
Rails.cache.clear
ActionMailer::Base.deliveries.clear
CypressOnRails::SmartFactoryWrapper.reload

nil
