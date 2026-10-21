require "rails_helper"

RSpec.describe "Telemetry request context", :telemetry, type: :request do
  let!(:other_before) { create(:user) }
  let(:user) { create(:user, password: "senha-segura") }
  let!(:other_after) { create(:user) }

  def request_completed = telemetry_lines("action_controller.request_completed")

  it "tags the request with its X-Request-Id and the session user" do
    sign_in_as(user)

    get transactions_path

    line = request_completed.last
    expect(line["payload"]).to include("controller" => "TransactionsController", "action" => "index", "status" => 200)
    expect(line.dig("context", "request_id")).to eq(response.headers["X-Request-Id"])
    expect(line.dig("context", "user_id")).to eq(user.id)
  end

  it "leaves user_id out without a session" do
    get new_session_path

    line = request_completed.last
    expect(line.dig("context", "request_id")).to eq(response.headers["X-Request-Id"])
    expect(line["context"]).not_to have_key("user_id")
  end

  it "tags the login request with the user that just signed in" do
    user

    post session_path, params: { email_address: user.email_address, password: "senha-segura" }

    expect(request_completed.last["payload"]).to include("controller" => "SessionsController", "action" => "create")
    expect(request_completed.last.dig("context", "user_id")).to eq(user.id)
  end

  it "writes one unhandled error.reported sharing the request_id of the failed request" do
    sign_in_as(user)
    allow_any_instance_of(TransactionsController).to receive(:index).and_raise(RuntimeError, "boom")

    expect { get transactions_path }.to raise_error(RuntimeError, "boom")

    reported = telemetry_lines("error.reported")
    expect(reported.size).to eq(1)
    expect(reported.first["payload"]).to include("exception_class" => "RuntimeError", "message" => "boom", "handled" => false, "severity" => "error")
    expect(request_completed.last["payload"]).to include("action" => "index", "status" => 500)
    expect(reported.first.dig("context", "request_id")).to eq(request_completed.last.dig("context", "request_id"))
    expect(reported.first.dig("context", "request_id")).to be_present
  end
end
