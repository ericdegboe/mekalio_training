import { carryTo, inside } from "meka_renderers/material_drag"

function moveToTray(button) {
  const material = button.closest(".math-groups")
  const tray = material.querySelector("[data-counter-tray]")
  const returning = tray.contains(button)
  const target = returning ? material : tray
  const accepts = e => inside(target, e) && (!returning || e.clientY < tray.getBoundingClientRect().top)
  carryTo(button, e => accepts(e) ? target : null, () => button.form.requestSubmit(), button.querySelector(".math-object"))
}

function distribute(reserve) {
  const piles = reserve.nextElementSibling
  if (!piles?.matches(".math-piles")) return

  const deposit = event => {
    const pile = Array.from(piles.querySelectorAll(".math-pile")).find(el => inside(el, event))
    return pile?.querySelector("button.math-deposit")
  }
  for (const object of reserve.querySelectorAll(".math-object")) {
    carryTo(object, deposit, button => button.form.requestSubmit())
  }
  for (const drawer of piles.querySelectorAll("button.math-objects")) {
    for (const piece of drawer.querySelectorAll(".math-object")) {
      carryTo(piece, e => inside(reserve, e) ? reserve : null, () => drawer.form.requestSubmit())
    }
  }
}

function moveOnto(button, zone) {
  if (!zone) return
  carryTo(button, e => inside(zone, e) ? zone : null, () => button.form.requestSubmit())
}

export function mountCounterTrays(board) {
  board.querySelectorAll("[data-movable-counter] button").forEach(moveToTray)
  board.querySelectorAll(".math-reserve").forEach(distribute)
  for (const coin of board.querySelectorAll("button.math-coin")) moveOnto(coin, board.querySelector(".math-wallet"))
  for (const mass of board.querySelectorAll("button.math-mass")) moveOnto(mass, board.querySelectorAll(".scale-pan")[1])
}
