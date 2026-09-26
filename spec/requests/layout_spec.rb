require "rails_helper"

RSpec.describe "Layout", type: :request do
  it "loads the compiled Tailwind stylesheet" do
    get new_session_path

    assert_select "link[rel=stylesheet][href*=?]", "/assets/tailwind-"
  end
end
