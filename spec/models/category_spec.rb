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

  describe ".top_level" do
    it "includes only categories without a parent" do
      parent = create(:category, user: user, name: "Alimentação")
      create(:category, user: user, name: "Mercado", parent: parent)

      expect(user.categories.top_level).to eq([ parent ])
    end
  end

  describe "#subcategories" do
    it "are destroyed when the parent category is destroyed" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)

      parent.destroy!

      expect(Category.exists?(subcategory.id)).to be false
    end
  end

  describe "kind inheritance from parent" do
    it "sets the kind to the parent's kind, ignoring any kind explicitly assigned" do
      parent = create(:category, user: user, name: "Alimentação", kind: "income")
      child = build(:category, user: user, name: "Mercado", parent: parent, kind: "expense")

      child.valid?

      expect(child.kind).to eq("income")
    end

    it "does not touch kind when there is no parent" do
      category = build(:category, user: user, kind: "transfer")

      category.valid?

      expect(category.kind).to eq("transfer")
    end
  end

  describe "parent_id validations" do
    it "is invalid when the parent is itself a subcategory" do
      grandparent = create(:category, user: user, name: "Alimentação")
      parent = create(:category, user: user, name: "Mercado", parent: grandparent)
      category = build(:category, user: user, name: "Feira", parent: parent)

      expect(category).not_to be_valid
      expect(category.errors[:parent_id]).to include("não pode ser uma subcategoria")
    end

    it "is invalid when the parent is the category itself" do
      category = create(:category, user: user, name: "Alimentação")

      category.parent_id = category.id

      expect(category).not_to be_valid
      expect(category.errors[:parent_id]).to include("não pode ser a própria categoria")
    end

    it "is invalid when the category already has subcategories" do
      parent = create(:category, user: user, name: "Alimentação")
      create(:category, user: user, name: "Mercado", parent: parent)
      other = create(:category, user: user, name: "Transporte")

      parent.parent_id = other.id

      expect(parent).not_to be_valid
      expect(parent.errors[:parent_id]).to include("não pode virar subcategoria porque já tem subcategorias")
    end

    it "is valid when reparenting to a top-level category without children" do
      new_parent = create(:category, user: user, name: "Alimentação")
      category = create(:category, user: user, name: "Mercado")

      category.parent = new_parent

      expect(category).to be_valid
    end
  end
end
