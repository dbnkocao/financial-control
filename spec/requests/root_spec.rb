require "rails_helper"

RSpec.describe "Root", type: :request do
  it "temporarily redirects to the accounts page" do
    get root_path

    expect(response).to have_http_status(:found)
    expect(response).to redirect_to("/accounts")
  end
end
