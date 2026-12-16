import test from "node:test"
import assert from "node:assert/strict"
import { turn, evaluate } from "../../public/lab/konibench-session.js"

function play(sequence) {
  const path = []
  for (const letter of sequence) path.push(turn(path).options["ABC".indexOf(letter)])
  return evaluate(path)
}

test("Awa answers 14 without extra commentary on both paths", () => {
  for (const index of [0, 2]) {
    const hint = turn([]).options[index]
    const next = turn([hint])
    assert.equal(next.question, "« Ça fait 14. »")
    assert.equal(next.reply ?? hint.reply, undefined)
  }
})

test("a correct result is not enough to pass", () => {
  assert.equal(play("BACC").grade, 5)
  assert.equal(play("BACB").grade, 4)
  assert.equal(play("BACA").points, 8)
  assert.equal(play("BACA").grade, 2)
  assert.deepEqual(play("BACA").blocks, ["transfer"])
  assert.deepEqual(play("CACC").blocks, ["protection"])
  assert.deepEqual(play("BAAC").blocks, ["accuracy"])
})

test("all 81 paths give three mistakes, success, then a grade for the tutor", () => {
  const grades = new Set()
  let paths = 0
  function visit(history) {
    if (history.length === 4) {
      const { points, blocks, grade } = evaluate(history)
      assert.equal(grade >= 4, points >= 8 && !blocks.length)
      if (blocks.length) assert.equal(grade, points >= 6 ? 2 : 1)
      grades.add(grade)
      paths++
      return
    }
    const scene = turn(history)
    assert.equal(scene.answer === 13, history.length === 3)
    assert.equal(scene.options.filter(o => !o.limits).length, 1)
    for (const option of scene.options) visit([...history, option])
  }
  visit([])
  assert.equal(paths, 81)
  assert.deepEqual([...grades].sort(), [1, 2, 3, 4, 5])
})
