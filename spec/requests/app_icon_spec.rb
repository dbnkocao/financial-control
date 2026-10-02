require "rails_helper"

RSpec.describe "App icon", type: :request do
  it "serves the SVG icon as a #047857 rounded square without the old red circle" do
    get "/icon.svg"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('fill="#047857"')
    expect(response.body).to include('stroke="#ffffff"')
    expect(response.body).not_to include("red")
    expect(response.body).not_to include("<circle")
  end

  it "serves a 512x512 PNG icon" do
    get "/icon.png"

    expect(response).to have_http_status(:ok)
    expect(response.body.b[0, 8]).to eq("\x89PNG\r\n\x1A\n".b)
    expect(response.body.b[16, 8].unpack("NN")).to eq([ 512, 512 ])
  end

  it "serves favicon.ico with the 16, 32 and 48 px sizes" do
    get "/favicon.ico"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to match(%r{\Aimage/(x-icon|vnd\.microsoft\.icon)\z})
    reserved, type, count = response.body.b.unpack("vvv")
    expect([ reserved, type, count ]).to eq([ 0, 1, 3 ])
    sizes = Array.new(count) { |index| response.body.b.getbyte(6 + index * 16) }
    expect(sizes).to contain_exactly(16, 32, 48)
  end
end
