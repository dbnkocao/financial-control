require "rails_helper"

RSpec.describe CategoryRemoval do
  let(:user) { create(:user) }
  let(:account) { create(:account, user: user) }
  let(:import) { create(:import, account: account) }

  def transaction_for(category)
    create(:transaction, import: import, account: account, category: category, category_source: "manual")
  end

  describe "#remove" do
    it "destroys the category and its subcategories, uncategorizing transactions from both" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)
      parent_transaction = transaction_for(parent)
      subcategory_transaction = transaction_for(subcategory)

      CategoryRemoval.new(parent).remove

      expect(Category.exists?(parent.id)).to be false
      expect(Category.exists?(subcategory.id)).to be false
      expect(parent_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => nil, "category_source" => nil)
      expect(subcategory_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => nil, "category_source" => nil)
    end

    it "only affects its own transactions when removing an isolated subcategory, leaving the parent intact" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)
      parent_transaction = transaction_for(parent)
      subcategory_transaction = transaction_for(subcategory)

      CategoryRemoval.new(subcategory).remove

      expect(Category.exists?(parent.id)).to be true
      expect(Category.exists?(subcategory.id)).to be false
      expect(parent_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => parent.id, "category_source" => "manual")
      expect(subcategory_transaction.reload.slice(:category_id, :category_source)).to eq("category_id" => nil, "category_source" => nil)
    end

    it "destroys category_rules from the parent and from cascaded subcategories" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)
      create(:category_rule, user: user, category: parent, pattern: "mercado")
      create(:category_rule, user: user, category: subcategory, pattern: "feira")

      expect { CategoryRemoval.new(parent).remove }.to change(CategoryRule, :count).by(-2)
    end

    it "rolls back everything when destroying a subcategory fails partway through the cascade" do
      parent = create(:category, user: user, name: "Alimentação")
      subcategory = create(:category, user: user, name: "Mercado", parent: parent)
      parent_transaction = transaction_for(parent)
      subcategory_transaction = transaction_for(subcategory)

      allow_any_instance_of(Category).to receive(:destroy!).and_wrap_original do |original, *args|
        raise ActiveRecord::RecordNotDestroyed.new("boom") if original.receiver.id == subcategory.id
        original.call(*args)
      end

      expect { CategoryRemoval.new(parent).remove }.to raise_error(ActiveRecord::RecordNotDestroyed)

      expect(Category.exists?(parent.id)).to be true
      expect(Category.exists?(subcategory.id)).to be true
      expect(parent_transaction.reload.category_id).to eq(parent.id)
      expect(subcategory_transaction.reload.category_id).to eq(subcategory.id)
    end
  end
end
