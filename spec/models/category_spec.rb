require "rails_helper"

RSpec.describe Category, type: :model do
  let(:user) { create(:user) }

  describe "name" do
    it "is unique per user without regard to case" do
      create(:category, user: user, name: "Mercado")
      category = build(:category, user: user, name: "mercado")

      expect(category).not_to be_valid
      expect(category.errors[:name]).to be_present
    end

    it "can repeat another user's category name" do
      create(:category, name: "Mercado")

      expect(build(:category, user: user, name: "Mercado")).to be_valid
    end

    it "is required" do
      category = build(:category, name: "")

      expect(category).not_to be_valid
      expect(category.errors[:name]).to be_present
    end

    it "is stored without surrounding spaces" do
      category = create(:category, name: " Mercado ")

      expect(category.reload.name).to eq("Mercado")
    end
  end

  describe "kind" do
    it "must be expense, transfer or income" do
      category = build(:category, kind: "poupanca")

      expect(category).not_to be_valid
      expect(category.errors[:kind]).to be_present
    end

    it "has a Portuguese label for each kind" do
      labels = %w[expense transfer income].map { |kind| build(:category, kind: kind).kind_label }

      expect(labels).to eq([ "Despesa", "Transferência", "Receita" ])
    end
  end

  describe ".ordered" do
    it "groups by expense, transfer and income, then sorts by name" do
      create(:category, user: user, name: "Receita", kind: "income")
      create(:category, user: user, name: "Transferência", kind: "transfer")
      create(:category, user: user, name: "Mercado", kind: "expense")
      create(:category, user: user, name: "Alimentação fora", kind: "expense")

      expect(user.categories.ordered.map(&:name)).to eq([ "Alimentação fora", "Mercado", "Transferência", "Receita" ])
    end
  end
end
