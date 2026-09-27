class CategoryRulesController < ApplicationController
  def create
    @categories = Current.user.categories.ordered
    @creation = CategoryRuleCreation.new(Current.user, pattern: rule_params[:pattern], category: Current.user.categories.find(rule_params[:category_id]))

    if @creation.save
      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to transactions_path(uncategorized: 1), notice: created_notice, status: :see_other }
      end
    else
      respond_to do |format|
        format.turbo_stream { render :create_failed, status: :unprocessable_content }
        format.html { render :new, status: :unprocessable_content }
      end
    end
  end

  private
    def rule_params
      params.expect(category_rule: [ :pattern, :category_id ])
    end

    def created_notice
      "Regra criada, #{@creation.categorized_count} transações categorizadas"
    end
    helper_method :created_notice
end
