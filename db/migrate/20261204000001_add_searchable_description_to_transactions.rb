class AddSearchableDescriptionToTransactions < ActiveRecord::Migration[8.1]
  def up
    add_column :transactions, :searchable_description, :string

    Transaction.reset_column_information
    Transaction.find_each do |transaction|
      transaction.update_column(:searchable_description, Transaction.searchable_text(transaction.description))
    end

    change_column_null :transactions, :searchable_description, false
  end

  def down
    remove_column :transactions, :searchable_description
  end
end
