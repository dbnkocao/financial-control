require "rails_helper"

RSpec.describe EmailConfirmationsMailer, type: :mailer do
  it "sends the activation link to the user" do
    user = create(:user, :unconfirmed, email_address: "fulano@example.com")

    email = described_class.confirm(user)
    link = email.text_part.body.to_s[%r{https?://\S+/email_confirmations/(\S+)/edit}, 1]

    expect(email.to).to eq([ "fulano@example.com" ])
    expect(email.subject).to eq("Ative sua conta")
    expect(User.find_by_token_for(:email_confirmation, link)).to eq(user)
    expect(email.html_part.body.to_s).to include("/email_confirmations/#{link}/edit")
    expect(email.text_part.body.to_s).to include("2 dias")
  end
end
