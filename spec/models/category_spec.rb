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

    it "cannot be a label the reports use for grouped rows" do
      category = build(:category, user: user, name: ReportChart::UNCATEGORIZED_LABEL)

      expect(category).not_to be_valid
      expect(category.errors[:name]).to include("é reservado pelo sistema")
    end

    it "rejects a reserved label without regard to case" do
      expect(build(:category, user: user, name: "demais categorias")).not_to be_valid
    end

    it "accepts Outros" do
      expect(build(:category, user: user, name: "Outros")).to be_valid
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

  describe ".grouped_for" do
    it "lists top-level categories followed immediately by their own subcategories, both ordered" do
      food = create(:category, user: user, name: "Alimentação", kind: "expense")
      create(:category, user: user, name: "Restaurante", parent: food, kind: "expense")
      create(:category, user: user, name: "Mercado", parent: food, kind: "expense")
      transport = create(:category, user: user, name: "Transporte", kind: "expense")

      expect(Category.grouped_for(user).map(&:name)).to eq(
        [ "Alimentação", "Mercado", "Restaurante", "Transporte" ]
      )
    end

    it "only includes the given user's categories" do
      create(:category, name: "Categoria de outra pessoa")

      expect(Category.grouped_for(user)).to eq([])
    end
  end

  describe ".parent_options_for" do
    it "lists only the user's top-level categories, ordered by name" do
      transport = create(:category, user: user, name: "Transporte")
      food = create(:category, user: user, name: "Alimentação")
      pharmacy = create(:category, user: user, name: "Farmácia")
      create(:category, user: user, name: "Genéricos", parent: pharmacy)
      create(:category, name: "Categoria de outra pessoa")

      options = Category.parent_options_for(user, excluding: Category.new)

      expect(options).to eq([ [ "Alimentação", food.id ], [ "Farmácia", pharmacy.id ], [ "Transporte", transport.id ] ])
    end

    it "excludes the given record from the options" do
      category = create(:category, user: user, name: "Alimentação")
      other = create(:category, user: user, name: "Transporte")

      expect(Category.parent_options_for(user, excluding: category)).to eq([ [ "Transporte", other.id ] ])
    end

    it "is a no-op exclusion for a new record" do
      category = create(:category, user: user, name: "Alimentação")

      expect(Category.parent_options_for(user, excluding: Category.new)).to eq([ [ "Alimentação", category.id ] ])
    end
  end

  describe "#self_and_subcategory_ids" do
    it "lists the category id and the ids of its subcategories" do
      parent = create(:category, user: user)
      first = create(:category, user: user, parent: parent)
      second = create(:category, user: user, parent: parent)
      other_parent = create(:category, user: user)
      create(:category, user: user, parent: other_parent)

      expect(parent.self_and_subcategory_ids).to contain_exactly(parent.id, first.id, second.id)
    end

    it "is just the own id for a subcategory" do
      parent = create(:category, user: user)
      subcategory = create(:category, user: user, parent: parent)

      expect(subcategory.self_and_subcategory_ids).to eq([ subcategory.id ])
    end

    it "is just the own id for a top-level category without subcategories" do
      category = create(:category, user: user)
      create(:category, user: user)

      expect(category.self_and_subcategory_ids).to eq([ category.id ])
    end
  end

  describe "#subcategory?" do
    it "is true for a category with a parent" do
      parent = create(:category, user: user)
      category = build(:category, user: user, parent: parent)

      expect(category.subcategory?).to be true
    end

    it "is false for a top-level category" do
      expect(build(:category, user: user).subcategory?).to be false
    end
  end

  describe "#select_label" do
    it "prefixes the name with an em-dash for a subcategory" do
      parent = create(:category, user: user, name: "Alimentação")
      category = build(:category, user: user, name: "Mercado", parent: parent)

      expect(category.select_label).to eq("— Mercado")
    end

    it "is just the name for a top-level category" do
      expect(build(:category, user: user, name: "Alimentação").select_label).to eq("Alimentação")
    end
  end
end
