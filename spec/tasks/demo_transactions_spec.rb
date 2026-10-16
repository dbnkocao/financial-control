require "rails_helper"
require "rake"
load Rails.root.join("lib/tasks/demo.rake").to_s

RSpec.describe DemoTransactions do
  let(:user) { create(:user) }
  let(:today) { Date.new(2026, 10, 16) }

  before do
    DefaultImportFormats.new.create_for(user)
    DefaultCategories.new.create_for(user)
    { "Nubank" => "Conta Nubank", "Cartão Nubank" => "Cartão Nubank", "Cartão XP" => "Cartão XP" }.each do |name, format_name|
      user.accounts.create!(name:, import_format: user.import_formats.find_by!(name: format_name))
    end
  end

  around { |example| travel_to(today) { example.run } }

  def generate(months: 3, seed: 1) = described_class.new(user, random: Random.new(seed)).generate(months:)

  def account(name) = user.accounts.find_by!(name:)

  it "imports one completed statement per account for each of the last months, ending in the current one" do
    generate(months: 3)

    user.accounts.each do |account|
      expect(account.imports).to all(be_completed)
      expect(account.transactions.distinct.order(:reference_month).pluck(:reference_month))
        .to eq([ Date.new(2026, 8, 1), Date.new(2026, 9, 1), Date.new(2026, 10, 1) ])
    end
  end

  it "puts between 10 and 20 transactions in each statement, all dated inside their month and not after today" do
    generate(months: 3)

    Import.where(account: user.accounts).find_each do |import|
      expect(import.transactions.count).to be_between(10, 20)
      expect(import.imported_count).to eq(import.transactions.count)
      import.transactions.each do |transaction|
        expect(transaction.occurred_on.beginning_of_month).to eq(transaction.reference_month)
        expect(transaction.occurred_on).to be <= today
      end
    end
  end

  it "gives card statements a due date on the 9th of the next month and checking statements none" do
    generate(months: 2)

    expect(account("Cartão XP").imports.pluck(:statement_due_on))
      .to contain_exactly(Date.new(2026, 10, 9), Date.new(2026, 11, 9))
    expect(account("Nubank").imports.pluck(:statement_due_on)).to all(be_nil)
  end

  it "identifies checking transactions and leaves card transactions without an identifier" do
    generate(months: 2)

    expect(account("Nubank").transactions.pluck(:external_id)).to all(be_present)
    expect(account("Cartão Nubank").transactions.pluck(:external_id)).to all(be_nil)
  end

  it "makes the checking account receive a salary and pay rent and the card bill every month" do
    generate(months: 2)

    checking = account("Nubank").transactions
    salaries = checking.where(description: DemoTransactions::SALARY.description)
    expect(salaries.count).to eq(2)
    expect(salaries.pluck(:amount_cents)).to all(be_positive)
    expect(checking.where(description: DemoTransactions::RENT.description).count).to eq(2)
    expect(checking.where(description: DemoTransactions::BILL_PAYMENT.description).count).to eq(2)
    expect(checking.where.not(description: DemoTransactions::SALARY.description).pluck(:amount_cents)).to all(be_negative)
    expect(account("Cartão XP").transactions.pluck(:amount_cents)).to all(be_negative)
  end

  it "categorizes the bill payment by rule and most of the rest manually, with the user's own categories" do
    generate(months: 6)

    transactions = Transaction.where(account: user.accounts)
    bill_payments = transactions.where(description: DemoTransactions::BILL_PAYMENT.description)
    expect(bill_payments.pluck(:category_source).uniq).to eq([ "rule" ])
    expect(transactions.where(category_source: "manual").count).to be > transactions.count / 2
    expect(transactions.uncategorized.count).to be_positive
    expect(transactions.where.not(category_id: nil).pluck(:category_id).uniq - user.categories.ids).to be_empty
  end

  it "files each purchase under the category it was generated for" do
    generate(months: 2)

    supermarket = Transaction.where(account: user.accounts, description: "Supermercado Exemplo").where.not(category_id: nil)
    expect(supermarket.map { |transaction| transaction.category.name }.uniq).to eq([ "Mercado" ])
  end

  it "replaces its previous statements on a new run and keeps imports it did not generate" do
    uploaded = create(:import, account: account("Nubank"))
    generate(months: 3, seed: 1)

    generate(months: 2, seed: 2)

    expect(account("Cartão XP").imports.count).to eq(2)
    expect(account("Nubank").imports).to include(uploaded)
    expect(account("Nubank").imports.count).to eq(3)
    expect(Transaction.where(account: user.accounts).distinct.pluck(:reference_month))
      .to contain_exactly(Date.new(2026, 9, 1), Date.new(2026, 10, 1))
  end

  it "leaves other users' accounts untouched" do
    other_account = create(:account)

    generate(months: 1)

    expect(other_account.imports).to be_empty
  end

  it "rejects a period that is not positive" do
    expect { generate(months: 0) }.to raise_error(ArgumentError)
  end
end
