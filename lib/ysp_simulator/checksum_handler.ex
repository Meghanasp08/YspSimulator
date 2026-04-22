defmodule YspSimulator.ChecksumHandler do
  @moduledoc """
  Handles checksum generation and validation for both RSA and HMAC methods.
  """

  @doc """
  Validate request checksum
  """
  def validate_request(params, security_type) do
    case security_type do
      "IPGSECURE" -> validate_rsa(params)
      "MERSECURE" -> validate_hmac(params)
      _ -> {:error, "INVALID_SECURITY_TYPE"}
    end
  end

  @doc """
  Generate response checksum
  """
  def generate_response_checksum(params, security_type) do
    case security_type do
      "IPGSECURE" -> sign_rsa(params)
      "MERSECURE" -> sign_hmac(params)
      _ -> ""
    end
  end

  # RSA Validation
  defp validate_rsa(params) do
    # For simulator, we'll accept any checksum in development
    # In production, implement proper RSA verification
    {:ok, "CHECKSUM_VALID"}
  end

  # HMAC SHA-256 Validation
  defp validate_hmac(params) do
    # Extract checksum from params
    submitted_checksum = Map.get(params, "nar_checkSum", "")
    
    # TEST MODE: Skip validation if checksum is empty (for simulator testing)
    # In production, this should be strict
    if submitted_checksum == "" or submitted_checksum == nil do
      {:ok, "CHECKSUM_SKIPPED_TEST_MODE"}
    else
      # Build source string for validation
      source_string = build_source_string(params)
      
      # Get merchant key (hardcoded for simulator)
      merchant_key = get_merchant_key(params["nar_merId"])
      
      # Calculate expected checksum
      calculated_checksum = :crypto.mac(:hmac, :sha256, merchant_key, source_string)
        |> Base.encode16(case: :lower)
      
      if submitted_checksum == calculated_checksum do
        {:ok, "CHECKSUM_VALID"}
      else
        {:error, "CHECKSUM_MISMATCH"}
      end
    end
  end

  # RSA Signing
  defp sign_rsa(params) do
    # For simulator, generate a dummy signature
    # In production, implement proper RSA signing
    source_string = build_response_string(params)
    :crypto.hash(:sha256, source_string)
    |> Base.encode16(case: :upper)
  end

  # HMAC SHA-256 Signing
  defp sign_hmac(params) do
    source_string = build_response_string(params)
    merchant_key = get_merchant_key(params[:nar_merId])
    
    :crypto.mac(:hmac, :sha256, merchant_key, source_string)
    |> Base.encode16(case: :lower)
  end

  # Build source string for request validation (AR message)
  defp build_source_string(params) do
    [
      params["nar_msgType"],
      params["nar_merTxnTime"],
      params["nar_merBankCode"],
      params["nar_orderNo"],
      params["nar_merId"],
      params["nar_txnCurrency"],
      params["nar_txnAmount"],
      params["nar_remitterEmail"] || "",
      params["nar_remitterMobile"] || "",
      params["nar_cardType"] || "",
      params["nar_cardNo"] || "",
      params["nar_expirydate"] || "",
      params["nar_cvv"] || "",
      params["nar_nameoncard"] || "",
      params["nar_browserlanguage"] || "",
      params["nar_browserscreenheight"] || "",
      params["nar_browserscreenwidth"] || "",
      params["nar_browseruseragent"] || "",
      params["nar_checkSum"] || "",
      params["nar_paymentDesc"] || "",
      params["nar_version"] || "",
      params["nar_mcccode"] || "",
      params["nar_returnUrl"] || "",
      params["nar_Secure"] || ""
    ]
    |> Enum.join("|")
  end

  # Build source string for response (AC message)
  defp build_response_string(params) do
    [
      params[:nar_cardNo],
      params[:nar_cardType],
      params[:nar_debitAuthCode],
      params[:nar_debitAuthNo],
      params[:nar_merId],
      params[:nar_merTxnTime],
      params[:nar_msgType],
      params[:nar_narTxnId],
      params[:nar_narTxnTime],
      params[:nar_orderNo],
      params[:nar_remarks],
      params[:nar_remitterBankId],
      params[:nar_remitterName],
      params[:nar_txnAmount],
      params[:nar_txnCurrency]
    ]
    |> Enum.join("|")
  end

  # Get merchant key (hardcoded for testing)
  defp get_merchant_key(merchant_id) do
    # Default test key for all merchants
    # In production, fetch from database
    case merchant_id do
      "840000008400001" -> "test_merchant_key_12345"
      _ -> "default_test_key"
    end
  end
end
