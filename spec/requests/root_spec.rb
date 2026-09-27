require "rails_helper"

RSpec.describe "Root", type: :request do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }

  before { sign_in_as user }

  def transaction(reference_month, **attributes)
    create(:transaction, import: import, account: account, reference_month: reference_month, **attributes)
  end

  around { |example| travel_to(Date.new(2026, 9, 26)) { example.run } }

  it "redirects to the current month when it has a transaction" do
    transaction(Date.new(2026, 9, 1))
    transaction(Date.new(2026, 8, 1))

    get root_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/reports/2026-09")
  end

  it "redirects to the user's most recent month with data when the current month has none" do
    create(:transaction, reference_month: Date.new(2026, 7, 1))
    transaction(Date.new(2026, 6, 1))
    transaction(Date.new(2026, 5, 1))
    create(:transaction, reference_month: Date.new(2026, 8, 1))

    get root_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/reports/2026-06")
  end

  it "redirects to a month after the current one when it is the most recent with data" do
    transaction(Date.new(2026, 8, 1))
    transaction(Date.new(2026, 11, 1))

    get root_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/reports/2026-11")
  end

  it "redirects to the current month when the user has no transaction" do
    create(:transaction, reference_month: Date.new(2026, 7, 1))

    get root_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/reports/2026-09")
  end

  it "reaches the report from the Tudo categorizado link" do
    transaction(Date.new(2026, 9, 1), amount_cents: -4000, category: create(:category, user: user, name: "Mercado"), category_source: "manual")
    get transactions_path(uncategorized: 1)
    link = css_select("[data-component=empty-state] a").first["href"]

    get link
    follow_redirect!

    expect(request.path).to eq("/reports/2026-09")
    assert_select "tbody tr td", text: "Mercado"
  end

  it "redirects a visitor without a session to the login page" do
    delete session_path

    get root_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to(new_session_path)
  end
end
