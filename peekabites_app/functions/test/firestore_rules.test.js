const {readFileSync} = require("node:fs");
const {join} = require("node:path");
const {after, before, beforeEach, test} = require("node:test");
const assert = require("node:assert/strict");

const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require("@firebase/rules-unit-testing");
const {
  deleteDoc,
  doc,
  getDoc,
  setDoc,
  Timestamp,
  updateDoc,
} = require("firebase/firestore");

const projectId = "demo-peekabites";
const mealId = "meal-1";
const createdAt = Timestamp.fromDate(new Date("2026-12-04T08:00:00Z"));
let testEnvironment;

function mealRef(firestore, userId, id = mealId) {
  return doc(firestore, "users", userId, "meals", id);
}

function foodItem(overrides = {}) {
  return {
    name: "Rice",
    servingAmount: 1,
    servingUnit: "serving",
    servings: 2,
    calories: 200,
    protein: 10,
    carbohydrates: 40,
    fat: 4,
    nutritionSource: "user_entered",
    ...overrides,
  };
}

function mealData(userId, overrides = {}) {
  return {
    userId,
    category: "lunch",
    items: [foodItem()],
    calories: 200,
    protein: 10,
    carbohydrates: 40,
    fat: 4,
    createdAt,
    ...overrides,
  };
}

function userData(userId, overrides = {}) {
  return {
    email: `${userId}@example.com`,
    subscriptionTier: "free",
    createdAt,
    ...overrides,
  };
}

before(async () => {
  testEnvironment = await initializeTestEnvironment({
    projectId,
    firestore: {
      rules: readFileSync(
        join(__dirname, "..", "..", "firestore.rules"),
        "utf8",
      ),
    },
  });
});

after(async () => {
  await testEnvironment.cleanup();
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const firestore = context.firestore();
    await setDoc(mealRef(firestore, "alice"), mealData("alice"));
    await setDoc(mealRef(firestore, "bob"), mealData("bob"));
    await setDoc(doc(firestore, "users", "alice"), userData("alice"));
    await setDoc(doc(firestore, "users", "bob"), userData("bob"));
  });
});

test("an owner can read, update, and delete their meal", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();
  const meal = mealRef(firestore, "alice");

  await assertSucceeds(getDoc(meal));
  await assertSucceeds(updateDoc(meal, {category: "dinner"}));
  await assertSucceeds(deleteDoc(meal));
});

test("a user cannot read another user's meal", async () => {
  const firestore = testEnvironment.authenticatedContext("bob").firestore();

  await assertFails(getDoc(mealRef(firestore, "alice")));
});

test("a user cannot update or delete another user's meal", async () => {
  const firestore = testEnvironment.authenticatedContext("bob").firestore();
  const meal = mealRef(firestore, "alice");

  await assertFails(updateDoc(meal, {category: "dinner"}));
  await assertFails(deleteDoc(meal));
});

test("an owner cannot change userId or createdAt", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();
  const meal = mealRef(firestore, "alice");

  await assertFails(updateDoc(meal, {userId: "bob"}));
  await assertFails(
    updateDoc(meal, {
      createdAt: Timestamp.fromDate(new Date("2026-12-05T08:00:00Z")),
    }),
  );
});

test("a valid owner meal can be created", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();

  await assertSucceeds(
    setDoc(
      mealRef(firestore, "alice", "new-meal"),
      mealData("alice", {
        items: [
          foodItem({
            fdcId: 123,
            servings: 50,
            usdaDataType: "Foundation",
            usdaDescription: "Rice, cooked",
          }),
        ],
      }),
    ),
  );
});

test(
  "a legacy meal above 50 servings remains readable and can be edited",
  async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        mealRef(context.firestore(), "alice"),
        mealData("alice", {items: [foodItem({servings: 51})]}),
      );
    });

    const firestore = testEnvironment.authenticatedContext("alice").firestore();
    const meal = mealRef(firestore, "alice");
    const beforeUpdate = await assertSucceeds(getDoc(meal));

    assert.equal(beforeUpdate.data().items[0].servings, 51);
    await assertSucceeds(updateDoc(meal, {category: "dinner"}));
    const afterUpdate = await getDoc(meal);
    assert.equal(afterUpdate.data().items[0].servings, 51);

    await assertSucceeds(updateDoc(meal, {items: [foodItem({servings: 50})]}));
    const reducedMeal = await getDoc(meal);
    assert.equal(reducedMeal.data().items[0].servings, 50);
  },
);

test(
  "category-only updates are allowed for legacy single-item meals",
  async () => {
    const legacyItem = {
      name: "Old rice",
      servings: 2,
      calories: 200,
      protein: 10,
      carbohydrates: 40,
      fat: 4,
    };
    const legacyMeal = mealRef(
      testEnvironment.authenticatedContext("alice").firestore(),
      "alice",
      "legacy-single",
    );
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        mealRef(context.firestore(), "alice", "legacy-single"),
        mealData("alice", {items: [legacyItem]}),
      );
    });

    await assertSucceeds(updateDoc(legacyMeal, {category: "dinner"}));

    const updated = await getDoc(legacyMeal);
    assert.equal(updated.data().category, "dinner");
    assert.equal(updated.data().items[0].name, "Old rice");
    assert.equal(updated.data().items[0].servings, 2);
  },
);

test(
  "legacy multi-item meals can be read and deleted but not edited",
  async () => {
    const multiItems = [
      foodItem(),
      foodItem({
        name: "Chicken",
        calories: 150,
        protein: 20,
        carbohydrates: 0,
        fat: 5,
      }),
    ];
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await setDoc(
        mealRef(context.firestore(), "alice", "legacy-multi"),
        mealData("alice", {
          items: multiItems,
          calories: 350,
          protein: 30,
          carbohydrates: 40,
          fat: 9,
        }),
      );
    });

    const firestore = testEnvironment
      .authenticatedContext("alice")
      .firestore();
    const meal = mealRef(firestore, "alice", "legacy-multi");
    const saved = await assertSucceeds(getDoc(meal));
    assert.equal(saved.data().items.length, 2);

    await assertFails(updateDoc(meal, {category: "dinner"}));
    await assertSucceeds(deleteDoc(meal));
  },
);

test("new and modified serving quantities cannot exceed 50", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();

  await assertFails(
    setDoc(
      mealRef(firestore, "alice", "too-many-servings"),
      mealData("alice", {items: [foodItem({servings: 50.5})]}),
    ),
  );
  await assertFails(
    updateDoc(mealRef(firestore, "alice"), {
      items: [foodItem({servings: 50.5})],
    }),
  );

  const legacyMeal = mealRef(firestore, "alice", "legacy-high-servings");
  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    await setDoc(
      mealRef(context.firestore(), "alice", "legacy-high-servings"),
      mealData("alice", {items: [foodItem({servings: 51})]}),
    );
  });
  await assertFails(
    updateDoc(legacyMeal, {
      items: [foodItem({servings: 51.5})],
    }),
  );
});

test("malformed items are rejected on create and update", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();
  const missingName = foodItem();
  delete missingName.name;
  const invalidItems = [
    "not a map",
    missingName,
    {...foodItem(), name: ""},
    {...foodItem(), name: "   "},
    {...foodItem(), name: 42},
    {...foodItem(), servingAmount: 0},
    {...foodItem(), servingUnit: 42},
    {...foodItem(), servings: -1},
    {...foodItem(), servings: 50.5},
    {...foodItem(), calories: -1},
    {...foodItem(), protein: -1},
    {...foodItem(), carbohydrates: -1},
    {...foodItem(), fat: -1},
    {...foodItem(), nutritionSource: "unknown"},
    {...foodItem(), fdcId: "not-an-integer"},
    {...foodItem(), fdcId: -1},
    {...foodItem(), usdaDataType: 42},
    {...foodItem(), usdaDescription: 42},
    {...foodItem(), unexpectedField: true},
  ];

  for (const [index, item] of invalidItems.entries()) {
    await assertFails(
      setDoc(
        mealRef(firestore, "alice", `invalid-${index}`),
        mealData("alice", {items: [item]}),
      ),
    );
  }

  await assertFails(
    updateDoc(mealRef(firestore, "alice"), {
      items: [{...foodItem(), fat: -1}],
    }),
  );
});

test("meal nutrition totals must match the single item", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();

  await assertFails(
    setDoc(
      mealRef(firestore, "alice", "mismatched-totals"),
      mealData("alice", {calories: 201}),
    ),
  );
  await assertFails(
    updateDoc(mealRef(firestore, "alice"), {calories: 201}),
  );
});

test("rejects empty or multiple items on create and update", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();

  for (const [index, items] of [
    [],
    [foodItem(), foodItem({name: "Chicken"})],
  ].entries()) {
    await assertFails(
      setDoc(
        mealRef(firestore, "alice", `invalid-count-${index}`),
        mealData("alice", {items}),
      ),
    );
    await assertFails(updateDoc(mealRef(firestore, "alice"), {items}));
  }
});

test("an owner can update their profile and preferences", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();
  const user = doc(firestore, "users", "alice");

  await assertSucceeds(
    updateDoc(user, {
      displayName: "Alice",
      dietaryPreference: "vegan",
      allergens: ["milk", "soy"],
      updatedAt: Timestamp.now(),
    }),
  );

  const saved = await getDoc(user);
  assert.equal(saved.data().displayName, "Alice");
  assert.equal(saved.data().dietaryPreference, "vegan");
  assert.deepEqual(saved.data().allergens, ["milk", "soy"]);
});

test("profile updates cannot change account identity fields", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();
  const user = doc(firestore, "users", "alice");

  await assertFails(
    updateDoc(user, {
      subscriptionTier: "premium",
      updatedAt: Timestamp.now(),
    }),
  );
  await assertFails(
    updateDoc(user, {
      email: "other@example.com",
      updatedAt: Timestamp.now(),
    }),
  );
  await assertFails(
    updateDoc(user, {
      createdAt: Timestamp.fromDate(new Date("2026-12-05T08:00:00Z")),
      updatedAt: Timestamp.now(),
    }),
  );
});

test("a user cannot update another user's profile", async () => {
  const firestore = testEnvironment.authenticatedContext("bob").firestore();

  await assertFails(
    updateDoc(doc(firestore, "users", "alice"), {
      displayName: "Not Alice",
      updatedAt: Timestamp.now(),
    }),
  );
});

test("invalid profile values and unexpected fields are rejected", async () => {
  const firestore = testEnvironment.authenticatedContext("alice").firestore();
  const user = doc(firestore, "users", "alice");

  const invalidUpdates = [
    {displayName: "a".repeat(61), updatedAt: Timestamp.now()},
    {dietaryPreference: "keto", updatedAt: Timestamp.now()},
    {allergens: ["milk", "unknown"], updatedAt: Timestamp.now()},
    {allergens: "milk", updatedAt: Timestamp.now()},
    {
      allergens: [
        "milk",
        "egg",
        "fish",
        "shellfish",
        "peanuts",
        "tree_nuts",
        "wheat",
        "gluten",
        "soy",
        "sesame",
        "milk",
      ],
      updatedAt: Timestamp.now(),
    },
    {displayName: "Alice"},
    {displayName: "Alice", updatedAt: Timestamp.now(), admin: true},
  ];

  for (const update of invalidUpdates) {
    await assertFails(updateDoc(user, update));
  }
});

test("user documents can be created only with the expected keys", async () => {
  const carol = testEnvironment.authenticatedContext("carol").firestore();
  await assertSucceeds(
    setDoc(doc(carol, "users", "carol"), userData("carol")),
  );

  const dave = testEnvironment.authenticatedContext("dave").firestore();
  await assertFails(
    setDoc(doc(dave, "users", "dave"), {
      ...userData("dave"),
      admin: true,
    }),
  );

  const erin = testEnvironment.authenticatedContext("erin").firestore();
  await assertFails(
    setDoc(doc(erin, "users", "erin"), {
      ...userData("erin"),
      subscriptionTier: "premium",
    }),
  );
});
