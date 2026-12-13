defmodule SpinWeb.WheelUI do
  use SpinWeb, :html

  attr :names, :list, required: true
  attr :spin, :map, default: nil
  attr :count, :integer, required: true
  attr :id, :string, default: "wheel"
  attr :size, :string, default: "md"

  def wheel(assigns) do
    ~H"""
    <div
      id={@id}
      class={["spin-wheel", "spin-wheel-#{@size}"]}
      phx-hook="Wheel"
      data-names={Jason.encode!(@names)}
      data-spin={Jason.encode!(@spin)}
    >
      <div class="spin-wheel-rotor">
        <canvas id={"#{@id}-canvas"} role="img" aria-label="Prize wheel"></canvas>
      </div>
      <div class="spin-wheel-hub">
        <span class="spin-wheel-count">{@count}</span>
        <span class="spin-wheel-label">{entry_label(@count)}</span>
      </div>
      <div class="spin-wheel-pointer" aria-hidden="true">
        <svg viewBox="0 0 36 48" fill="currentColor">
          <path d="M18 47 3.4 20.6C1.4 16.5 2.6 12 8.6 12h18.8c6 0 7.2 4.5 5.2 8.6L18 47Z" />
        </svg>
      </div>
    </div>
    """
  end

  attr :winner, :map, default: nil
  attr :close_event, :string, default: nil
  attr :transparent, :boolean, default: false
  slot :actions

  def winner_overlay(assigns) do
    ~H"""
    <div
      :if={@winner}
      id="winner-overlay"
      class={["winner-layer", @transparent && "winner-layer-transparent"]}
      role="dialog"
      aria-modal="true"
      aria-label="Winner"
    >
      <div class="winner-card">
        <p class="winner-kicker">Winner</p>
        <p class="winner-name">{@winner.display_name}</p>
        <div :if={@close_event || @actions != []} class="winner-actions">
          <button :if={@close_event} class="btn btn-ghost" phx-click={@close_event}>
            Continue
          </button>
          {render_slot(@actions)}
        </div>
      </div>
      <canvas id="confetti-canvas" class="confetti-canvas" phx-hook="Confetti" aria-hidden="true"></canvas>
    </div>
    """
  end

  attr :participants, :list, required: true
  attr :current_user_id, :integer, default: nil
  attr :current_participant_id, :integer, default: nil
  attr :kick_event, :string, default: nil
  attr :title, :string, default: "In the wheel"

  def participants_panel(assigns) do
    ~H"""
    <section class="panel">
      <div class="panel-head">
        <h2>{@title}</h2>
        <span class="badge badge-neutral">{length(@participants)}</span>
      </div>
      <ol :if={@participants != []} class="participant-list">
        <li :for={participant <- @participants}>
          <.avatar name={participant.display_name} class="avatar-sm" />
          <span class="participant-name">{participant.display_name}</span>
          <span
            :if={
              (!is_nil(@current_user_id) && participant.user_id == @current_user_id) ||
                (!is_nil(@current_participant_id) &&
                   participant.id == @current_participant_id)
            }
            class="you-badge"
          >
            you
          </span>
          <button
            :if={@kick_event}
            class="kick-button"
            type="button"
            phx-click={@kick_event}
            phx-value-id={participant.id}
            data-confirm={"Remove #{participant.display_name} from the wheel?"}
          >
            Kick
          </button>
        </li>
      </ol>
      <p :if={@participants == []} class="muted">Nobody has joined yet.</p>
    </section>
    """
  end

  attr :name, :string, required: true
  attr :class, :any, default: nil

  def avatar(assigns) do
    colors = ~w(#e4572e #0e6b4f #2f7f9e #c97c5d #5c6b78 #b56576)
    color = Enum.at(colors, :erlang.phash2(assigns.name, length(colors)))
    initial = (String.first(assigns.name) || "?") |> String.upcase()

    assigns = assign(assigns, color: color, initial: initial)

    ~H"""
    <span class={["avatar-initial", @class]} style={"--avatar-color: #{@color}"} aria-hidden="true">
      {@initial}
    </span>
    """
  end

  attr :url, :string, required: true
  attr :class, :any, default: nil

  def qr(assigns) do
    assigns = assign(assigns, :svg, SpinWeb.QR.svg(assigns.url))

    ~H"""
    <div :if={@svg} class={["qr-frame", @class]}>
      {raw(@svg)}
    </div>
    """
  end

  defp entry_label(1), do: "entry"
  defp entry_label(_count), do: "entries"

  def player_count(1), do: "1 player"
  def player_count(count), do: "#{count} players"
end
