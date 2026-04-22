defmodule YspSimulatorWeb.PaymentGatewayController do
  use YspSimulatorWeb, :controller
  
  alias YspSimulator.{TransactionStore, OtpGenerator, ChecksumHandler}

  @doc """
  Receive payment request (AR message) from merchant
  """
  def receive_payment(conn, params) do
    IO.inspect(params, label: "Received Payment Request")
    
    # Generate transaction ID
    transaction_id = generate_transaction_id()
    
    # Extract security type
    security_type = params["nar_Secure"] || "MERSECURE"
    
    # Validate checksum
    case ChecksumHandler.validate_request(params, security_type) do
      {:ok, _} ->
        # Generate OTP
        otp = OtpGenerator.generate()
        
        # Store transaction
        TransactionStore.store(transaction_id, %{
          transaction_id: transaction_id,
          order_no: params["nar_orderNo"],
          merchant_id: params["nar_merId"],
          amount: params["nar_txnAmount"],
          currency: params["nar_txnCurrency"] || "242",
          card_number: params["nar_cardNo"],
          card_type: params["nar_cardType"],
          customer_name: params["nar_nameoncard"],
          customer_email: params["nar_remitterEmail"],
          customer_mobile: params["nar_remitterMobile"],
          return_url: params["nar_returnUrl"],
          merchant_txn_time: params["nar_merTxnTime"],
          security_type: security_type,
          otp: otp,
          otp_created_at: DateTime.utc_now(),
          otp_attempts: 0,
          status: "OTP_PENDING",
          raw_params: params
        })
        
        # Redirect to OTP page
        redirect(conn, to: ~p"/otp/#{transaction_id}")
      
      {:error, reason} ->
        # Return error response
        send_error_response(conn, params, "78", "Checksum validation failed: #{reason}")
    end
  end

  @doc """
  Display OTP page
  """
  def show_otp(conn, %{"transaction_id" => transaction_id}) do
    case TransactionStore.get(transaction_id) do
      nil ->
        conn
        |> put_status(404)
        |> text("Transaction not found")
      
      transaction ->
        render(conn, :otp,
          layout: false,
          transaction_id: transaction_id,
          amount: transaction.amount,
          currency: transaction.currency,
          masked_mobile: mask_mobile(transaction.customer_mobile),
          attempts_remaining: 3 - transaction.otp_attempts,
          error_message: nil
        )
    end
  end

  @doc """
  Verify OTP submission
  """
  def verify_otp(conn, %{"transaction_id" => transaction_id, "otp" => submitted_otp}) do
    case TransactionStore.get(transaction_id) do
      nil ->
        json(conn, %{error: "Transaction not found"})
      
      transaction ->
        # Check if OTP expired
        if OtpGenerator.expired?(transaction.otp_created_at) do
          handle_otp_failure(conn, transaction, "TO", "OTP expired")
        else
          # Validate OTP
          case OtpGenerator.validate(submitted_otp, transaction.otp, transaction.otp_attempts + 1) do
            {:ok, _} ->
              # OTP valid - process payment
              process_payment_success(conn, transaction)
            
            {:error, _reason, response_code} ->
              # Update attempts
              attempts = transaction.otp_attempts + 1

              TransactionStore.update(transaction_id, %{
                otp_attempts: attempts
              })

              if attempts >= 3 do
                handle_otp_failure(conn, transaction, response_code, "Invalid OTP")
              else
                render(conn, :otp,
                  layout: false,
                  transaction_id: transaction_id,
                  amount: transaction.amount,
                  currency: transaction.currency,
                  masked_mobile: mask_mobile(transaction.customer_mobile),
                  attempts_remaining: 3 - attempts,
                  error_message: "Invalid OTP. Please try again."
                )
              end
          end
        end
    end
  end

  # Process successful payment
  defp process_payment_success(conn, transaction) do
    # Generate authorization details
    auth_code = "00"
    auth_number = generate_auth_number()
    nar_txn_id = transaction.transaction_id
    nar_txn_time = format_timestamp(DateTime.utc_now())
    
    # Update transaction
    TransactionStore.update(transaction.transaction_id, %{
      status: "APPROVED",
      auth_code: auth_code,
      auth_number: auth_number,
      nar_txn_time: nar_txn_time
    })
    
    # Build AC response
    response_params = build_ac_response(transaction, %{
      nar_debitAuthCode: auth_code,
      nar_debitAuthNo: auth_number,
      nar_narTxnId: nar_txn_id,
      nar_narTxnTime: nar_txn_time,
      nar_remarks: "Approved"
    })
    
    # Render auto-submit form to send response back to merchant
    render_payment_response(conn, transaction.return_url, response_params, "Successful")
  end

  # Handle OTP failure
  defp handle_otp_failure(conn, transaction, response_code, message) do
    TransactionStore.update(transaction.transaction_id, %{
      status: "FAILED",
      failure_reason: message
    })
    
    response_params = build_ac_response(transaction, %{
      nar_debitAuthCode: response_code,
      nar_debitAuthNo: "",
      nar_narTxnId: transaction.transaction_id,
      nar_narTxnTime: format_timestamp(DateTime.utc_now()),
      nar_remarks: message
    })
    
    # Render auto-submit form to send response back to merchant
    render_payment_response(conn, transaction.return_url, response_params, "Failed")
  end

  # Build AC (Authorization Complete) response
  defp build_ac_response(transaction, extra_params) do
    base_params = %{
      nar_msgType: "AC",
      nar_narTxnId: extra_params.nar_narTxnId,
      nar_narTxnTime: extra_params.nar_narTxnTime,
      nar_merTxnTime: transaction.merchant_txn_time,
      nar_orderNo: transaction.order_no,
      nar_merId: transaction.merchant_id,
      nar_txnCurrency: transaction.currency,
      nar_txnAmount: transaction.amount,
      nar_remitterName: transaction.customer_name,
      nar_remitterBankId: "TEST0001",
      nar_debitAuthCode: extra_params.nar_debitAuthCode,
      nar_debitAuthNo: extra_params.nar_debitAuthNo,
      nar_cardType: transaction.card_type,
      nar_cardNo: mask_card(transaction.card_number),
      nar_remarks: extra_params.nar_remarks,
      nar_paymentId: extra_params.nar_narTxnId
    }
    
    # Generate checksum
    checksum = ChecksumHandler.generate_response_checksum(base_params, transaction.security_type)
    
    Map.put(base_params, :nar_checkSum, checksum)
  end

  # Render payment response page (auto-submit form to merchant)
  defp render_payment_response(conn, return_url, response_params, status) do
    # Convert atom keys to strings for the template
    response_params_string = 
      response_params
      |> Enum.map(fn {k, v} -> {to_string(k), to_string(v)} end)
      |> Enum.into(%{})
    
    render(conn, :payment_success,
      layout: false,
      return_url: return_url,
      response_params: response_params_string,
      status: status
    )
  end

  # Send error response
  defp send_error_response(conn, params, error_code, message) do
    response_params = %{
      nar_msgType: "AC",
      nar_orderNo: params["nar_orderNo"],
      nar_merId: params["nar_merId"],
      nar_debitAuthCode: error_code,
      nar_remarks: message
    }
    
    return_url = params["nar_returnUrl"]
    render_payment_response(conn, return_url, response_params, "Failed")
  end

  # Helper functions
  defp generate_transaction_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :rand.uniform(999999)
    "#{timestamp}#{random}"
  end

  defp generate_auth_number do
    :rand.uniform(999999)
    |> Integer.to_string()
    |> String.pad_leading(6, "0")
  end

  defp format_timestamp(datetime) do
    datetime
    |> DateTime.to_naive()
    |> NaiveDateTime.to_string()
    |> String.replace(~r/[^0-9]/, "")
    |> String.slice(0, 14)
  end

  defp mask_card(card_number) when is_binary(card_number) do
    case String.length(card_number) do
      len when len >= 12 ->
        first = String.slice(card_number, 0, 4)
        last = String.slice(card_number, -4, 4)
        "#{first}XXXXXXXX#{last}"
      _ ->
        card_number
    end
  end
  defp mask_card(_), do: "XXXXXXXXXXXX"

  defp mask_mobile(mobile) when is_binary(mobile) do
    case String.length(mobile) do
      len when len >= 6 ->
        prefix = String.slice(mobile, 0, 3)
        "#{prefix} XXX XXXX"
      _ ->
        "XXX XXX XXXX"
    end
  end
  defp mask_mobile(_), do: "XXX XXX XXXX"
end
