require "rails_helper"

RSpec.describe "Sidebar navigation", type: :system do
  it "opens and closes the off-canvas sidebar on a mobile viewport" do
    user = create(:user)

    Capybara.current_window.resize_to(390, 844)

    visit new_session_path
    fill_in "E-mail", with: user.email_address
    fill_in "Senha", with: "senha-segura"
    click_on "Entrar"
    expect(page).to have_selector("[data-component=sidebar]")

    visit accounts_path
    expect(page).to have_selector("[data-disclosure-target='backdrop']", visible: :hidden)

    click_on "Abrir menu"

    expect(page).to have_selector("[data-disclosure-target='backdrop']", visible: :visible)

    find("[data-disclosure-target='backdrop']").click

    expect(page).to have_selector("[data-disclosure-target='backdrop']", visible: :hidden)
  end
end
