require "rails_helper"

RSpec.describe "Categorize modal", type: :system do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }
  let!(:category) { create(:category, user: user, name: "Transporte") }

  around { |example| perform_enqueued_jobs { example.run } }

  before { sign_in_as user }

  def open_modal_for(description)
    within("tr", text: description) { click_on "Categorizar" }
  end

  it "opens prefilled, categorizes with a rule and bulk apply, closes and removes the row from the queue" do
    clicked = create(:transaction, import: import, account: account, description: "UBER TRIP 01")
    other = create(:transaction, import: import, account: account, description: "UBER TRIP 02")
    unrelated = create(:transaction, import: import, account: account, description: "PADARIA")

    visit transactions_path(category_id: "none")
    open_modal_for("UBER TRIP 01")

    within("dialog") do
      expect(page).to have_field("Padrão", with: "UBER TRIP 01")
      expect(page).to have_unchecked_field("Criar regra")
      expect(page).to have_unchecked_field("Aplicar às outras transações sem categoria com o mesmo padrão")
      select "Transporte", from: "Categoria"
      fill_in "Padrão", with: "UBER TRIP"
      check "Criar regra"
      check "Aplicar às outras transações sem categoria com o mesmo padrão"
      click_on "Salvar"
    end

    expect(page).to have_no_css("dialog[open]")
    expect(page).to have_no_css("tr", text: "UBER TRIP 01")
    expect(page).to have_text("Transação categorizada. As demais estão sendo atualizadas em segundo plano.")
    expect(user.category_rules.pluck(:pattern, :category_id)).to eq([ [ "UBER TRIP", category.id ] ])
    expect(clicked.reload).to have_attributes(category_id: category.id, category_source: "manual")
    expect(other.reload).to have_attributes(category_id: category.id, category_source: "rule")
    expect(unrelated.reload.category_id).to be_nil
  end

  it "keeps the modal open and shows the error when the rule already exists" do
    create(:category_rule, user: user, category: category, pattern: "uber trip")
    create(:transaction, import: import, account: account, description: "UBER TRIP 01")

    visit transactions_path(category_id: "none")
    open_modal_for("UBER TRIP 01")

    within("dialog") do
      select "Transporte", from: "Categoria"
      fill_in "Padrão", with: "UBER TRIP"
      check "Criar regra"
      click_on "Salvar"
      expect(page).to have_text("Padrão já está em uso")
    end
    expect(page).to have_css("dialog[open]")
    expect(page).to have_css("tr", text: "UBER TRIP 01")
  end

  it "preselects the current category and updates the row outside the queue" do
    create(:transaction, import: import, account: account, description: "UBER TRIP 01", category: category, category_source: "rule")
    create(:category, user: user, name: "Lazer")

    visit transactions_path
    open_modal_for("UBER TRIP 01")

    within("dialog") do
      expect(page).to have_select("Categoria", selected: "Transporte")
      select "Lazer", from: "Categoria"
      click_on "Salvar"
    end

    expect(page).to have_no_css("dialog[open]")
    expect(page).to have_css("tr", text: /UBER TRIP 01.*Lazer/m)
  end
end
