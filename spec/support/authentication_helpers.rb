module AuthenticationHelpers
  def sign_in_as(user, password: "senha-segura")
    post session_path, params: { email_address: user.email_address, password: password }
    expect(response).to redirect_to(root_url)
  end
end

module SystemAuthenticationHelpers
  def sign_in_as(user, password: "senha-segura")
    visit new_session_path
    fill_in "E-mail", with: user.email_address
    fill_in "Senha", with: password
    click_on "Entrar"
    expect(page).to have_selector("[data-component=sidebar]")
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
  config.include SystemAuthenticationHelpers, type: :system
end
