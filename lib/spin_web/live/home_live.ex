defmodule SpinWeb.HomeLive do
  use SpinWeb, :live_view

  alias Spin.Events

  def mount(_params, _session, socket) do
    {:ok, assign(socket, page_title: nil)}
  end

  def handle_event("join", %{"code" => code}, socket) do
    case Events.get_event_by_code(code) do
      nil ->
        {:noreply, put_flash(socket, :error, "No wheel found with that code.")}

      event ->
        {:noreply, push_navigate(socket, to: "/w/#{event.code}")}
    end
  end

  def render(assigns) do
    ~H"""
    <div class="page">
      <section class="landing-hero">
        <div>
          <p class="eyebrow">Live prize wheel</p>
          <h1 class="display-title landing-title">
            Spin the wheel.<br /> Pick a <em>winner.</em>
          </h1>
          <p class="landing-lead">
            Create a room, share the code, and let everyone watch the same wheel spin in
            real time. Built for streams, giveaways and community nights.
          </p>

          <div class="landing-actions">
            <%= if @current_scope do %>
              <.link href={~p"/events"} class="btn btn-primary">Your events</.link>
              <.link href={~p"/events#new"} class="btn btn-ghost">Create a wheel</.link>
            <% else %>
              <.link href={~p"/users/register"} class="btn btn-primary">Create an account</.link>
              <.link href={~p"/users/log-in"} class="btn btn-ghost">Log in</.link>
            <% end %>
          </div>

          <div class="code-box">
            <p class="code-box-label">Have a room code?</p>
            <form class="code-form" phx-submit="join">
              <input
                class="input input-bordered w-full"
                name="code"
                maxlength="6"
                placeholder="ABC123"
                autocomplete="off"
                autocapitalize="characters"
                spellcheck="false"
                required
              />
              <button class="btn btn-primary" type="submit">Join</button>
            </form>
          </div>
        </div>

        <div class="landing-visual" aria-hidden="true">
          <div class="landing-wheel-wrap">
            <div class="landing-wheel"></div>
            <div class="landing-pointer">
              <svg viewBox="0 0 36 48" fill="currentColor">
                <path d="M18 47 3.4 20.6C1.4 16.5 2.6 12 8.6 12h18.8c6 0 7.2 4.5 5.2 8.6L18 47Z" />
              </svg>
            </div>
          </div>
        </div>
      </section>

      <section id="how" class="mt-16">
        <div class="section-head">
          <p class="eyebrow">Three steps</p>
          <h2 class="display-title text-3xl sm:text-4xl">From code to winner in under a minute.</h2>
        </div>
        <div class="steps">
          <article class="step-card">
            <span class="step-number">01</span>
            <h3>Create a wheel</h3>
            <p>Sign in, name the event and get a six-character room code instantly.</p>
          </article>
          <article class="step-card">
            <span class="step-number">02</span>
            <h3>Share the code</h3>
            <p>Players open the link, sign in and take a slot with their game nickname.</p>
          </article>
          <article class="step-card">
            <span class="step-number">03</span>
            <h3>Spin together</h3>
            <p>One click picks a winner. Every screen and the stream reveal it together.</p>
          </article>
        </div>
      </section>

      <section class="mt-16">
        <div class="section-head">
          <p class="eyebrow">Built for the whole room</p>
          <h2 class="display-title text-3xl sm:text-4xl">Everything a live draw needs.</h2>
        </div>
        <div class="feature-grid">
          <article class="feature-card">
            <div class="feature-icon"><.icon name="hero-user-circle" class="size-5" /></div>
            <h3>Accounts for everyone</h3>
            <p>Players join with a username. No duplicate nicknames, no IP collisions.</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon"><.icon name="hero-bolt" class="size-5" /></div>
            <h3>Live on every screen</h3>
            <p>
              One server picks the winner. Every phone, projector and stream shows the same result.
            </p>
          </article>
          <article class="feature-card">
            <div class="feature-icon"><.icon name="hero-tv" class="size-5" /></div>
            <h3>Made for streams</h3>
            <p>Open the clean screen view or a transparent OBS overlay and keep your layout.</p>
          </article>
          <article class="feature-card">
            <div class="feature-icon"><.icon name="hero-shield-check" class="size-5" /></div>
            <h3>Host controls</h3>
            <p>Close registration, lock renames, change spin time and kick anyone mid-event.</p>
          </article>
        </div>
      </section>
    </div>
    """
  end
end
