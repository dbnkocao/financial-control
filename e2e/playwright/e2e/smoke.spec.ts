import { test, expect, createUser, signIn } from "../support/fixtures"

test("signs in", async ({ page }) => {
  const user = await createUser()
  await signIn(page, user)
  await expect(page).toHaveURL(/\/reports\//)
})
