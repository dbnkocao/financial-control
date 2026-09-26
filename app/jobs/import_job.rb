class ImportJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError

  def perform(import) = Imports::Process.new(import).call
end
