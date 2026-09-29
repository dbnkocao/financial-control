require "rails_helper"

RSpec.describe "Regexp.timeout" do
  it "caps every Regexp#match at 2 seconds, so a bad ImportFormat pattern can't hang a worker" do
    expect(Regexp.timeout).to eq(2)
  end
end
