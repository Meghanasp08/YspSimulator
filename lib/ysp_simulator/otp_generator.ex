defmodule YspSimulator.OtpGenerator do
  @moduledoc """
  Generates and validates OTPs for payment transactions.
  """

  @doc """
  Generate a random 6-digit OTP
  """
  def generate do
    :rand.uniform(999999)
    |> Integer.to_string()
    |> String.pad_leading(6, "0")
  end

  @doc """
  Validate OTP
  Returns {:ok, message} or {:error, reason}
  """
  def validate(submitted_otp, stored_otp, attempt_count \\ 1) do
    cond do
      attempt_count > 3 ->
        {:error, "OTP_ATTEMPTS_EXCEEDED", "65"}
      
      submitted_otp == stored_otp ->
        {:ok, "OTP_VALID"}
      
      true ->
        {:error, "INVALID_OTP", "N7"}
    end
  end

  @doc """
  Check if OTP has expired (5 minutes validity)
  """
  def expired?(created_at) do
    five_minutes_ago = DateTime.add(DateTime.utc_now(), -300, :second)
    DateTime.compare(created_at, five_minutes_ago) == :lt
  end
end
