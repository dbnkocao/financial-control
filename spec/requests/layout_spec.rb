require "rails_helper"

RSpec.describe "Layout", type: :request do
  let(:user) { create(:user) }

  it "loads the compiled Tailwind stylesheet" do
    get new_session_path

    assert_select "link[rel=stylesheet][href*=?]", "/assets/tailwind-"
  end

  it "links favicon.ico first and keeps the png, svg and apple touch icons" do
    get new_session_path

    assert_select "head link[rel=icon][href=?][sizes=any]", "/favicon.ico"
    assert_select "head link[rel=icon][href=?][type=?]", "/icon.png", "image/png"
    assert_select "head link[rel=icon][href=?][type=?]", "/icon.svg", "image/svg+xml"
    assert_select "head link[rel=apple-touch-icon][href=?]", "/icon.png"
    icon_hrefs = css_select("head link[rel=icon]").map { |link| link["href"] }
    expect(icon_hrefs.first).to eq("/favicon.ico")
  end

  describe "navigation" do
    it "shows the app name, the accounts link and the sign out button to a signed-in user" do
      sign_in_as user

      get accounts_path

      assert_select "[data-component=sidebar] a[href=?]", root_path, text: "Controle de Gastos"
      assert_select "nav a[href=?]", accounts_path, text: "Contas"
      assert_select "header form[action=?] button", session_path, text: "Sair"
    end

    it "is hidden from a visitor" do
      get new_session_path

      assert_select "nav", count: 0
    end

    it "marks the accounts link as the current page inside the accounts section" do
      sign_in_as user

      [ accounts_path, new_account_path ].each do |path|
        get path

        assert_select "nav a[href=?][aria-current=page]", accounts_path
      end
    end

    it "marks no link as current outside its section" do
      sign_in_as user

      get new_registration_path

      assert_select "nav a[aria-current]", count: 0
    end

    it "expands the Categorias dropdown and marks Regras as current on category_rules pages" do
      sign_in_as user

      get category_rules_path

      assert_select "nav button[aria-expanded=true]", text: /Categorias/
      assert_select "nav a[href=?][aria-current=page]", category_rules_path
    end

    it "expands the Categorias dropdown and marks it current on the categories page" do
      sign_in_as user

      get categories_path

      assert_select "nav button[aria-expanded=true]", text: /Categorias/
      assert_select "nav a[href=?][aria-current=page]", categories_path
    end

    it "collapses the Categorias dropdown outside its section" do
      sign_in_as user

      get accounts_path

      assert_select "nav button[aria-expanded=false]", text: /Categorias/
    end
  end

  describe "notices" do
    it "shows a notice as a status message" do
      sign_in_as user
      format = create(:import_format, :csv, user: user)

      post accounts_path, params: { account: { name: "Nubank", import_format_id: format.id } }

      follow_redirect!

      assert_select "[role=status]", text: "Conta criada"
    end

    it "shows an alert as an alert message" do
      post session_path, params: { email_address: "ninguem@example.com", password: "senha-errada" }

      assert_select "[role=alert]", text: "E-mail ou senha inválidos"
    end
  end

  describe "title" do
    it "suffixes the page title with the app name" do
      sign_in_as user

      get accounts_path

      assert_select "title", text: "Contas · Controle de Gastos"
    end
  end
end
