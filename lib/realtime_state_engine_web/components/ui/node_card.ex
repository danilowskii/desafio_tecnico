defmodule RealtimeStateEngineWeb.NodeCard do
  use Phoenix.Component

  def card(assigns) do
    ~H"""
    <div class={[
      "relative overflow-hidden rounded-xl border p-5 shadow-lg transition-all duration-300",
      @node.status == "ok" && "bg-emerald-950/30 border-emerald-500/30 text-emerald-400",
      @node.status == "warning" && "bg-amber-950/30 border-amber-500/30 text-amber-400",
      @node.status == "critical" &&
        "bg-rose-950/30 border-rose-500/50 text-rose-400 shadow-rose-900/20 animate-pulse"
    ]}>
      <div class="flex justify-between items-center mb-4">
        <p class="font-mono text-sm font-medium tracking-wider opacity-80">
          NÓ {@node.machine_identifier}
        </p>
        <div class="flex items-center gap-2">
          <span class={[
            "h-2.5 w-2.5 rounded-full",
            @node.status == "ok" && "bg-emerald-500 shadow-[0_0_8px_rgba(16,185,129,0.8)]",
            @node.status == "warning" && "bg-amber-500 shadow-[0_0_8px_rgba(245,158,11,0.8)]",
            @node.status == "critical" && "bg-rose-500 shadow-[0_0_8px_rgba(244,63,94,0.8)]"
          ]}>
          </span>
          <p class="text-xs font-bold uppercase tracking-widest">{@node.status}</p>
        </div>
      </div>

      <div class="mt-4 rounded-lg bg-black/40 p-3 backdrop-blur-sm border border-white/5">
        <ul class="space-y-2">
          <%= for {key, value} <- @node.payload do %>
            <li class="flex justify-between items-center border-b border-white/5 pb-1 last:border-0 last:pb-0">
              <span class="font-mono text-[11px] text-slate-400 uppercase tracking-wider">
                {key |> to_string() |> String.replace("_", " ")}
              </span>
              <span class="font-mono text-xs font-semibold text-slate-100 text-right max-w-[50%] truncate">
                {to_string(value)}
              </span>
            </li>
          <% end %>
        </ul>
      </div>
    </div>
    """
  end
end
