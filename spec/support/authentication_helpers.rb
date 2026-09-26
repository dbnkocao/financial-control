module AuthenticationHelpers
  def sign_in_as(user, password: "senha-segura")
    post session_path, params: { email_address: user.email_address, password: password }
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
end
