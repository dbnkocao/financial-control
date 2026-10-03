class ApplyCategoryToMatchingJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError

  def perform(user, pattern, category) = Categories::ApplyToMatching.new(user, pattern: pattern, category: category).call
end
