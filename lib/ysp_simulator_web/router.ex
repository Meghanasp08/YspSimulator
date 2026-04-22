defmodule YspSimulatorWeb.Router do
  use YspSimulatorWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {YspSimulatorWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  # Payment gateway pipeline (no CSRF protection for external POST requests)
  pipeline :payment_gateway do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
  end

  # Payment gateway routes (simulating Narada SECURE)
  scope "/", YspSimulatorWeb do
    pipe_through :payment_gateway

    # Main payment endpoint (receives AR messages from merchants)
    post "/pgpayments", PaymentGatewayController, :receive_payment
    get "/pgpayments", PaymentGatewayController, :receive_payment
    
    # OTP pages
    get "/otp/:transaction_id", PaymentGatewayController, :show_otp
    post "/otp/:transaction_id/verify", PaymentGatewayController, :verify_otp
  end

  # Admin routes
  scope "/admin", YspSimulatorWeb do
    pipe_through :browser

    get "/transactions", AdminController, :transactions
    post "/transactions/clear", AdminController, :clear_transactions
  end

  # Home page
  scope "/", YspSimulatorWeb do
    pipe_through :browser

    get "/", PageController, :home
  end

  # Other scopes may use custom stacks.
  # scope "/api", YspSimulatorWeb do
  #   pipe_through :api
  # end
end
