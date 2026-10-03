require "rails_helper"

RSpec.describe ApplyCategoryToMatchingJob, type: :job do
  include ActiveJob::TestHelper

  it "categorizes the matching uncategorized transactions" do
    account = create(:account)
    import = create(:import, account: account)
    category = create(:category, user: account.user)
    match = create(:transaction, import: import, account: account, description: "UBER TRIP")

    described_class.perform_now(account.user, "uber", category)

    expect(match.reload).to have_attributes(category_id: category.id, category_source: "rule")
  end

  it "is discarded without error when the category was deleted before it ran" do
    user = create(:user)
    category = create(:category, user: user)
    described_class.perform_later(user, "uber", category)
    category.destroy!
    allow(Categories::ApplyToMatching).to receive(:new)

    expect { perform_enqueued_jobs(only: described_class) }.not_to raise_error

    expect(Categories::ApplyToMatching).not_to have_received(:new)
  end
end
