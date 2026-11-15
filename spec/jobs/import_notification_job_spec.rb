require "rails_helper"

RSpec.describe ImportNotificationJob do
  include ActiveJob::TestHelper

  let(:user) { create(:user) }
  let(:import) { create(:import, user:, account: create(:account, user:), status: :completed) }

  it "notifies the import owner" do
    described_class.perform_now(import)

    expect(Notification.where(user:).pluck(:import_id, :read_at)).to eq([ [ import.id, nil ] ])
  end

  it "retries a failed notification later and notifies on the next attempt" do
    calls = 0
    real_call = ImportNotification.instance_method(:call)
    allow_any_instance_of(ImportNotification).to receive(:call) do |notification|
      calls += 1
      if calls == 1
        raise ActiveRecord::ConnectionNotEstablished
      else
        real_call.bind_call(notification)
      end
    end

    described_class.perform_later(import)
    perform_enqueued_jobs
    expect(Notification.where(import:)).to be_empty
    expect(described_class).to have_been_enqueued.with(import)

    perform_enqueued_jobs

    expect(Notification.where(import:).count).to eq(1)
  end

  it "discards the job when the import was deleted before it ran" do
    described_class.perform_later(import)
    import.destroy!

    expect { perform_enqueued_jobs }.not_to raise_error
    expect(Notification.count).to eq(0)
  end
end
