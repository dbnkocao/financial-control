class FailStaleImportsJob < ApplicationJob
  queue_as :default

  def perform = Imports::FailStale.new.call
end
