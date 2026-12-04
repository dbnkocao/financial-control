require "rails_helper"

RSpec.describe Imports::FailStale do
  include ActiveJob::TestHelper

  let(:old) { (Import::STALE_AFTER + 1.minute).ago }

  it "fails stale pending and processing imports and notifies the owner" do
    stale_pending = create(:import).tap { |import| import.update_columns(updated_at: old) }
    stale_processing = create(:import, status: "processing").tap { |import| import.update_columns(updated_at: old) }

    expect { described_class.new.call }
      .to have_enqueued_job(ImportNotificationJob).with(stale_pending)
      .and have_enqueued_job(ImportNotificationJob).with(stale_processing)

    expect([ stale_pending.reload, stale_processing.reload ]).to all(be_failed)
    expect(stale_processing.error_message).to eq(Import::ABANDONED)
  end

  it "leaves recent and finished imports alone" do
    recent = create(:import, status: "processing")
    completed = create(:import, status: "completed").tap { |import| import.update_columns(updated_at: old) }

    expect { described_class.new.call }.not_to have_enqueued_job(ImportNotificationJob)

    expect(recent.reload).to be_processing
    expect(completed.reload).to be_completed
  end
end
