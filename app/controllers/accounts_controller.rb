class AccountsController < ApplicationController
  def index
    @accounts = Current.user.accounts.alphabetically
  end

  def new
    @account = Current.user.accounts.new
  end

  def create
    @account = Current.user.accounts.new(account_params)

    if @account.save
      redirect_to accounts_path, notice: "Conta criada"
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def account_params
      params.expect(account: [ :name, :kind ])
    end
end
