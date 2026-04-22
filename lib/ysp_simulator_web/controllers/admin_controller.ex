defmodule YspSimulatorWeb.AdminController do
  use YspSimulatorWeb, :controller
  
  alias YspSimulator.TransactionStore

  def transactions(conn, _params) do
    transactions = TransactionStore.all()
    
    render(conn, :transactions,
      layout: false,
      transactions: transactions
    )
  end

  def clear_transactions(conn, _params) do
    TransactionStore.clear()
    redirect(conn, to: ~p"/admin/transactions")
  end
end
