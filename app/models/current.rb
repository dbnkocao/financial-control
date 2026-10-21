class Current < ActiveSupport::CurrentAttributes
  attribute :session
  delegate :user, to: :session, allow_nil: true

  def session=(value)
    super
    Rails.event.set_context(user_id: value.user_id) if value
  end
end
