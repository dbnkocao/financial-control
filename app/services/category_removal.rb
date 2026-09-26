class CategoryRemoval
  def initialize(category)
    @category = category
  end

  def remove
    ActiveRecord::Base.transaction do
      @category.transactions.update_all(category_id: nil, category_source: nil)
      @category.destroy!
    end
  end
end
