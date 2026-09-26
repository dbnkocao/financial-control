class ImportsController < ApplicationController
  def new
    @accounts = Current.user.accounts.alphabetically
    @import = Import.new
  end

  def create
    account = Current.user.accounts.find(import_params[:account_id])
    @import = account.imports.new(file: import_params[:file])

    if @import.save
      ImportJob.perform_later(@import)
      redirect_to @import
    else
      @accounts = Current.user.accounts.alphabetically
      render :new, status: :unprocessable_content
    end
  end

  def show
    @import = Current.user.imports.find(params[:id])
  end

  private
    def import_params
      params.expect(import: [ :account_id, :file ])
    end
end
