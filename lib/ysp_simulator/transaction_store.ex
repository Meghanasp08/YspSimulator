defmodule YspSimulator.TransactionStore do
  @moduledoc """
  In-memory transaction storage using Agent for logging and tracking payment transactions.
  """
  use Agent

  def start_link(_opts) do
    Agent.start_link(fn -> %{} end, name: __MODULE__)
  end

  @doc """
  Store a new transaction
  """
  def store(transaction_id, data) do
    Agent.update(__MODULE__, fn state ->
      Map.put(state, transaction_id, Map.put(data, :timestamp, DateTime.utc_now()))
    end)
  end

  @doc """
  Get a transaction by ID
  """
  def get(transaction_id) do
    Agent.get(__MODULE__, fn state -> Map.get(state, transaction_id) end)
  end

  @doc """
  Update existing transaction
  """
  def update(transaction_id, updates) do
    Agent.update(__MODULE__, fn state ->
      case Map.get(state, transaction_id) do
        nil -> state
        existing -> Map.put(state, transaction_id, Map.merge(existing, updates))
      end
    end)
  end

  @doc """
  Get all transactions (for admin view)
  """
  def all do
    Agent.get(__MODULE__, fn state -> 
      state
      |> Enum.map(fn {_id, data} -> data end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
    end)
  end

  @doc """
  Clear all transactions (for testing)
  """
  def clear do
    Agent.update(__MODULE__, fn _state -> %{} end)
  end
end
