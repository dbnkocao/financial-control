require "rails_helper"

RSpec.describe "Account pages", type: :request do
  let(:user) { create(:user) }

  before { sign_in_as user }

  def button_classes(variant, icon: false) = ApplicationController.helpers.button_classes(variant, icon: icon)

  it "shows the empty state with the new account button when there are no accounts" do
    get accounts_path

    assert_select "[data-component=empty-state]" do
      assert_select "*", text: /Nenhuma conta cadastrada/
      assert_select "a[href=?][class=?]", new_account_path, button_classes(:primary), text: "Nova conta"
    end
    assert_select "table", count: 0
  end

  it "lists accounts in the table component with edit links and delete buttons" do
    account = create(:account, user: user, name: "Nubank")

    get accounts_path

    assert_select "[data-component=empty-state]", count: 0
    assert_select "table tbody tr", 1 do
      assert_select "a[href=?][class=?]", edit_account_path(account), button_classes(:secondary, icon: true), text: "Editar"
      assert_select "form[action=?] button[class=?]", account_path(account), button_classes(:danger, icon: true), text: "Apagar"
    end
    assert_select "a[href=?][class=?]", new_account_path, button_classes(:primary), text: "Nova conta"
  end

  it "shows a long account name whole inside its cell" do
    long_name = "Conta corrente conjunta com um nome bem comprido para testar quebra"
    create(:account, user: user, name: long_name)

    get accounts_path

    assert_select "table td", text: long_name
  end

  it "links every visible field of the new and edit forms to a label" do
    account = create(:account, user: user)

    [ new_account_path, edit_account_path(account) ].each do |path|
      get path

      fields = css_select("form input:not([type=hidden]):not([type=submit]), form select")
      expect(fields).not_to be_empty, path
      fields.each do |field|
        expect(css_select("label[for='#{field["id"]}']")).to be_present, "#{path}: #{field["name"]}"
        expect(css_select("[data-component=field] ##{field["id"]}")).to be_present, "#{path}: #{field["name"]} outside the field component"
      end
    end
  end

  it "marks the name field as invalid on a repeated name" do
    create(:account, user: user, name: "Nubank")

    post accounts_path, params: { account: { name: "nubank" } }

    assert_select "#account_name[aria-invalid=true][aria-describedby=name_error]"
  end
end
