import { fetchUser } from "../api";

const user = await fetchUser("42");
document.title = user.name;
