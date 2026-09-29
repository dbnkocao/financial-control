require "rails_helper"

RSpec.describe ImportJob, type: :job do
  include ActiveJob::TestHelper

  it "processes the import until it is completed" do
    account = create(:account, import_format: create(:import_format, :conta_nubank))
    import = build(:import, account:)
    import.file.attach(io: file_fixture("nubank_checking.csv").open, filename: "nubank_checking.csv")
    import.save!

    described_class.perform_now(import)

    expect(import.reload).to be_completed
    expect(import.imported_count).to eq(3)
  end

  it "is discarded without error when the import was deleted before it ran" do
    import = create(:import)
    described_class.perform_later(import)
    import.destroy!
    allow(Imports::Process).to receive(:new)

    expect { perform_enqueued_jobs(only: described_class) }.not_to raise_error

    expect(Imports::Process).not_to have_received(:new)
    expect(performed_jobs.map { |job| job["job_class"] }).to eq([ "ImportJob" ])
  end
end
